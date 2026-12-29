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
    public static let returnTimeout: Duration = .seconds(15)
    /// How long an on-demand service is watched before the result is "Starts When Needed".
    public static let onDemandGrace: Duration = .seconds(3)
    static let pollInterval: Duration = .milliseconds(100)

    private let catalog: Catalog
    private let catalogSearch: ServiceSearch
    private let lookup: any ProcessLookup
    private let stopper: ServiceStopper
    private let helper: any PrivilegedHelper
    private let user: uid_t
    private let loadIndex: @Sendable () -> LaunchdJobIndex
    private let fileExists: @Sendable (String) -> Bool
    private let sleep: @Sendable (Duration) async -> Void
    private let state = Mutex(State())

    private struct State {
        var index: LaunchdJobIndex?
        var others: [Service] = []
    }

    // MARK: - Initialization
    public init(catalog: Catalog, lookup: any ProcessLookup, stopper: ServiceStopper, helper: any PrivilegedHelper, user: uid_t,
                index: @escaping @Sendable () -> LaunchdJobIndex = { LaunchdJobIndex() },
                fileExists: @escaping @Sendable (String) -> Bool = { FileManager.default.fileExists(atPath: $0) },
                sleep: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }) {
        self.catalog = catalog
        catalogSearch = ServiceSearch(catalog.services)
        self.lookup = lookup
        self.stopper = stopper
        self.helper = helper
        self.user = user
        loadIndex = index
        self.fileExists = fileExists
        self.sleep = sleep
    }

    // MARK: - Scanning
    public func scan() async -> ServiceSnapshot {
        let index = jobIndex()
        let helperStatus = await helper.status()
        let running = Dictionary(grouping: lookup.all(), by: \.path)

        func isRunning(_ definition: JobDefinition) -> Bool {
            let target = ServiceTarget(definition, user: user)
            return running[definition.program]?.contains(where: target.matches) ?? false
        }
        func availability(of service: Service) -> Availability {
            let definitions = service.jobs.compactMap(index.definition)
            let active = definitions.filter(isRunning)
            if active.isEmpty { return definitions.contains { fileExists($0.program) } ? .notRunning : .missing }
            return active.contains { $0.job.domain == .system } && helperStatus != .enabled ? .needsHelper : .ready
        }

        var result: [String: Availability] = [:]
        for service in catalog.services { result[service.id] = availability(of: service) }

        // Everything else Apple runs through launchd, by process name. A job that shares its executable with a
        // catalog service belongs to that service and isn't listed twice.
        let catalogNames = Set(catalog.services.map(\.id))
        let catalogPrograms = Set(catalog.services.flatMap(\.jobs).compactMap { index.definition(for: $0)?.program })
        let outside = index.definitions.filter { !catalogNames.contains($0.processName) && !catalogPrograms.contains($0.program) }
        var others: [Service] = []
        for (name, definitions) in Dictionary(grouping: outside, by: \.processName) where definitions.contains(where: isRunning) {
            let risk: RiskLevel = LockedServices.reason(forProcessNamed: name) == nil ? .safe : .locked
            let service = Service.other(id: name, risk: risk, jobs: definitions.map(\.job))
            others.append(service)
            result[name] = availability(of: service)
        }
        others.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        state.withLock { $0.others = others }
        return ServiceSnapshot(availability: result, helper: helperStatus)
    }

    public func search(_ query: String) -> [Service] {
        catalogSearch.results(for: query) + ServiceSearch.others(state.withLock { $0.others }, matching: query)
    }

    public func requestHelperApproval() async { await helper.requestApproval() }

    // MARK: - Restarting
    public func restart(_ service: Service) async -> RestartOutcome {
        guard service.risk != .locked, LockedServices.reason(forProcessNamed: service.id) == nil else { return .failed(.permissionDenied) }
        let index = jobIndex()
        var outcomes: [RestartOutcome] = []
        for definition in distinctTargets(service.jobs.compactMap(index.definition)) { outcomes.append(await restart(definition)) }
        return Self.merge(outcomes)
    }

    /// Several labels can run one executable (`mds_stores` has two). Their processes can't be told apart, so they are
    /// restarted once: a second pass would stop the instance that just came back. `always` wins, because then
    /// launchd promises to bring one of them back.
    private func distinctTargets(_ definitions: [JobDefinition]) -> [JobDefinition] {
        definitions.reduce(into: []) { kept, definition in
            let target = ServiceTarget(definition, user: user)
            guard let index = kept.firstIndex(where: { ServiceTarget($0, user: user) == target }) else { return kept.append(definition) }
            if kept[index].relaunch == .onDemand { kept[index] = definition }
        }
    }

    private func restart(_ definition: JobDefinition) async -> RestartOutcome {
        let target = ServiceTarget(definition, user: user)
        let before = lookup.all().filter(target.matches)
        // It quit by itself since the menu was drawn, so there is nothing to stop. Only a service that launchd keeps
        // alive should be back shortly. If it isn't, it is crashing, and that is not a success.
        guard !before.isEmpty else { return await watchForReturn(of: definition, target, after: []) }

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
            case .denied?, .locked?, .unknownService?, .invalidRequest?: .permissionDenied
            case .didNotStop?, .busy?: .didNotStop
            case nil: .helperUnavailable
            }
        }

        // What was said above is only a reason. The process table decides.
        let identities = Set(before.map(\.identity))
        let hasStopped = await wait(for: .seconds(1)) { [lookup] in
            !before.contains { old in
                guard let now = lookup.process(pid: old.pid) else { return false }
                return now.identity == old.identity && !now.isZombie
            }
        }
        guard hasStopped else { return .failed(refusal ?? .didNotStop) }

        return await watchForReturn(of: definition, target, after: identities)
    }

    private func watchForReturn(of definition: JobDefinition, _ target: ServiceTarget, after identities: Set<ProcessIdentity>) async -> RestartOutcome {
        guard definition.relaunch == .always || !identities.isEmpty else { return .startsWhenNeeded }
        let window = definition.relaunch == .always ? Self.returnTimeout : Self.onDemandGrace
        let hasReturned = await wait(for: window) { [lookup] in
            lookup.all().contains { target.matches($0) && !identities.contains($0.identity) }
        }
        if hasReturned { return .restarted }
        return definition.relaunch == .always ? .failed(.didNotReturn) : .startsWhenNeeded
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

    private func wait(for timeout: Duration, until condition: @Sendable () -> Bool) async -> Bool {
        var waited = Duration.zero
        while true {
            if condition() { return true }
            guard waited < timeout, !Task.isCancelled else { return false }
            await sleep(Self.pollInterval)
            waited += Self.pollInterval
        }
    }
}
