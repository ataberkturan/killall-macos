import Foundation
import ServiceControl
import Synchronization

/// The real `RestartService`. Every system call is behind a protocol, so tests run it against a scripted Mac.
///
/// Stopping and checking are separate on purpose. Whoever stops the process (this app for the user's own
/// services, the helper for the rest) only reports what it did. Whether the service really stopped and came
/// back is always read from the process table here, so a lost or wrong reply can't turn into a false success.
public final class SystemRestartService: RestartService {
    // MARK: - Properties
    /// How long a service that launchd keeps alive may take to return. launchd waits out the rest of a 10 second
    /// throttle interval when the service had just been started.
    static let returnTimeout: Duration = .seconds(15)
    /// How long a service that launchd doesn't bring back by itself is watched before the result is "Starts When Needed".
    static let onDemandGrace: Duration = .seconds(3)

    private let catalog: Catalog
    private let catalogSearch: ServiceSearch
    private let lookup: any ProcessLookup
    private let exits: any ExitWatcher
    private let stopper: ServiceStopper
    private let helper: any PrivilegedHelper
    private let user: uid_t
    private let loadIndex: @Sendable () -> LaunchdJobIndex
    private let fileExists: @Sendable (String) -> Bool
    private let poll: Poll
    private let state = Mutex(State())

    private struct State {
        var index: LaunchdJobIndex?
        var others: [Service] = []
    }

    // MARK: - Initialization
    public init(catalog: Catalog, lookup: any ProcessLookup, exits: any ExitWatcher, stopper: ServiceStopper,
                helper: any PrivilegedHelper, user: uid_t,
                index: @escaping @Sendable () -> LaunchdJobIndex = { LaunchdJobIndex() },
                fileExists: @escaping @Sendable (String) -> Bool = { FileManager.default.fileExists(atPath: $0) },
                sleep: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }) {
        self.catalog = catalog
        catalogSearch = ServiceSearch(catalog.services)
        self.lookup = lookup
        self.exits = exits
        self.stopper = stopper
        self.helper = helper
        self.user = user
        loadIndex = index
        self.fileExists = fileExists
        poll = Poll(sleep: sleep)
    }

    // MARK: - Scanning
    public func scan() async -> ServiceSnapshot {
        let helperStatus = await helper.status()
        let scanner = ServiceScanner(catalog: catalog, index: jobIndex(), processes: lookup.all(), helper: helperStatus,
                                     user: user, fileExists: fileExists)
        let others = scanner.others()
        state.withLock { $0.others = others }
        return ServiceSnapshot(availability: scanner.availability(of: catalog.services + others), helper: helperStatus)
    }

    public func search(_ query: String) -> [Service] {
        catalogSearch.results(for: query) + ServiceSearch.others(state.withLock { $0.others }, matching: query)
    }

    // MARK: - Approval
    public func helperStatus() async -> HelperStatus { await helper.status() }

    /// System Settings is opened only when there is a switch to turn on. macOS can remember an earlier approval, and
    /// someone sent there anyway would turn the switch off, which makes macOS quit the app.
    public func requestHelperApproval() async {
        var status = await helper.status()
        if status == .notRegistered {
            await helper.register()
            status = await helper.status()
        }
        if status == .requiresApproval { await helper.openSettings() }
    }

    /// Only while the helper waits for the approval: renewing ends a running helper.
    public func renewHelperRegistration() async {
        if await helper.status() == .requiresApproval { await helper.renewRegistration() }
    }

    // MARK: - Restarting
    public func restart(_ service: Service) async -> RestartOutcome {
        guard service.risk != .locked, LockedServices.reason(forProcessNamed: service.id) == nil else { return .failed(.permissionDenied) }
        let index = jobIndex()
        var outcomes: [RestartOutcome] = []
        for definition in distinctTargets(service.jobs.compactMap(index.definition)) { outcomes.append(await restart(definition)) }
        return Self.merge(outcomes)
    }

    /// Several labels can run one executable (`mds_stores` has two). Their processes can't be told apart, so they are
    /// restarted once: a second pass would stop the instance that just came back. The strongest promise wins, because
    /// then launchd has to bring one of them back.
    private func distinctTargets(_ definitions: [JobDefinition]) -> [JobDefinition] {
        definitions.reduce(into: []) { kept, definition in
            let target = ServiceTarget(definition, user: user)
            guard let index = kept.firstIndex(where: { ServiceTarget($0, user: user) == target }) else { return kept.append(definition) }
            if kept[index].relaunch < definition.relaunch { kept[index] = definition }
        }
    }

    private func restart(_ definition: JobDefinition) async -> RestartOutcome {
        let target = ServiceTarget(definition, user: user)
        let before = lookup.all().filter(target.matches)
        // It quit by itself since the menu was drawn, so there is nothing to stop. Only a service that launchd keeps
        // alive should be back shortly. If it isn't, it is crashing, and that is not a success.
        guard !before.isEmpty else { return await watchForReturn(of: definition, target, after: []) }
        let exitedCleanly = watchExits(of: before)

        let refusal: RestartFailure?
        switch definition.job.domain {
        case .user:
            refusal = switch await stopper.stop(target) {
            case .stopped, .notRunning: nil
            case .denied: .permissionDenied
            case .didNotStop: .didNotStop
            }
        case .system:
            refusal = switch await helper.stop(label: definition.job.label) {
            case .stopped?, .notRunning?: nil
            case .denied?, .locked?, .unknownService?, .invalidRequest?, .notAllowed?: .permissionDenied
            case .didNotStop?, .busy?: .didNotStop
            case nil: .helperUnavailable
            }
        }

        // What was said above is only a reason. The process table decides.
        let identities = Set(before.map(\.identity))
        let hasStopped = await poll.wait(for: .seconds(1)) { [lookup] in !before.contains(where: lookup.isRunning) }
        guard hasStopped else { return .failed(refusal ?? .didNotStop) }

        return await watchForReturn(of: definition, target, after: identities, exitedCleanly: exitedCleanly)
    }

    private func watchForReturn(of definition: JobDefinition, _ target: ServiceTarget,
                                after identities: Set<ProcessIdentity>, exitedCleanly: () -> Bool = { false }) async -> RestartOutcome {
        guard definition.relaunch != .onDemand || !identities.isEmpty else { return .startsWhenNeeded }
        let hasReturned: @Sendable () -> Bool = { [lookup] in
            lookup.all().contains { target.matches($0) && !identities.contains($0.identity) }
        }
        if await poll.wait(for: Self.onDemandGrace, until: hasReturned) { return .restarted }
        let isOnDemand = switch definition.relaunch {
        case .onDemand: true
        case .unlessCleanExit: exitedCleanly()
        case .always: false
        }
        if isOnDemand { return .startsWhenNeeded }
        return await poll.wait(for: Self.returnTimeout - Self.onDemandGrace, until: hasReturned) ? .restarted : .failed(.didNotReturn)
    }

    /// Whether every one of these processes ended with 0, to be asked once they are gone. An unknown ending is not a clean one.
    private func watchExits(of instances: [RunningProcess]) -> () -> Bool {
        let statuses = instances.map { instance in
            let status = exits.watch(pid: instance.pid)
            // The PID could have been reused before the watch began. Then the status is another process's.
            return lookup.isRunning(instance) ? status : { nil }
        }
        return { statuses.allSatisfy { $0() == 0 } }
    }

    /// The worst failure wins. Otherwise one job that came back is enough to say "restarted".
    static func merge(_ outcomes: [RestartOutcome]) -> RestartOutcome {
        let failures: [RestartFailure] = outcomes.compactMap { if case .failed(let failure) = $0 { failure } else { nil } }
        let order: [RestartFailure] = [.permissionDenied, .helperUnavailable, .didNotStop, .didNotReturn]
        if let worst = order.first(where: failures.contains) { return .failed(worst) }
        // No job of the service exists on this Mac. The store doesn't ask for that; never call it a success.
        guard !outcomes.isEmpty else { return .failed(.permissionDenied) }
        return outcomes.contains(.restarted) ? .restarted : .startsWhenNeeded
    }

    // MARK: - Helpers
    /// Read once. The directories are on the sealed system volume and only change with a macOS update.
    private func jobIndex() -> LaunchdJobIndex {
        if let index = state.withLock({ $0.index }) { return index }
        let index = loadIndex()
        state.withLock { $0.index = index }
        return index
    }
}
