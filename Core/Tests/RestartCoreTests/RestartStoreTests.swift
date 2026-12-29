import Testing
@testable import RestartCore

@MainActor
struct RestartStoreTests {
    // MARK: - Properties
    let catalog: Catalog

    // MARK: - Initialization
    init() throws { catalog = try Catalog.bundled() }

    // MARK: - Methods
    private func service(_ id: String) throws -> Service { try #require(catalog.service(id: id)) }

    private func makeStore(
        changing changes: [String: Availability] = [:],
        restart: @escaping @Sendable (Service) async -> RestartOutcome = { _ in .restarted }
    ) async -> RestartStore {
        let ready = Dictionary(uniqueKeysWithValues: catalog.services.map { ($0.id, Availability.ready) })
        let stub = StubService(states: ready.merging(changes) { $1 }, onRestart: restart)
        let store = RestartStore(catalog: catalog, service: stub, loginItem: StubLoginItem())
        await store.refresh()
        return store
    }

    // MARK: - Row state
    @Test func unknownServiceIsNotRunning() async throws {
        let store = RestartStore(catalog: catalog, service: StubService(states: [:]), loginItem: StubLoginItem())
        await store.refresh()
        #expect(try store.rowState(of: service("Dock")) == .notRunning)
        #expect(!store.isEnabled(.restartAll(.interface)))
    }

    @Test(arguments: [Availability.notRunning, .missing])
    func unavailableServiceIsDisabled(_ value: Availability) async throws {
        #expect(try await !makeStore(changing: ["Dock": value]).isEnabled(.service(service("Dock"))))
    }

    /// Choosing it leads to the one-time approval, so it has to be activatable.
    @Test func serviceThatNeedsApprovalCanBeChosenButIsNotInRestartAll() async throws {
        let dock = try service("Dock"), store = await makeStore(changing: ["Dock": .needsHelper])
        #expect(store.rowState(of: dock) == .needsHelper)
        #expect(store.isEnabled(.service(dock)))
        #expect(!store.restartAllTargets(in: .interface).contains(dock))
    }

    @Test func lockedServiceIsNeverEnabledOrRestarted() async {
        let locked = Service.other(id: "WindowServer", risk: .locked)
        let store = await makeStore(changing: ["WindowServer": .ready])
        #expect(locked.category == nil)
        #expect(store.rowState(of: locked) == .locked)
        #expect(!store.isEnabled(.service(locked)))
        #expect(await store.restart([locked]).isEmpty)
    }

    @Test func restartAllCoversOnlyReadySafeServices() async {
        let targets = await makeStore().restartAllTargets(in: .interface).map(\.id)
        #expect(targets.contains("Dock"))
        #expect(!targets.contains("Finder"))
    }

    @Test func navigationIsAlwaysEnabled() async {
        #expect(await makeStore().isEnabled(.back))
        #expect(await makeStore().isEnabled(.category(.audio)))
    }

    // MARK: - Restarting
    @Test func servicesAreRestartingUntilEachOneEnds() async throws {
        let probe = Probe()
        let store = await makeStore { service in await probe.record(service); return .restarted }
        probe.store = store
        let dock = try service("Dock"), audio = try service("coreaudiod")
        let results = await store.restart([dock, audio])
        #expect(probe.seen == [["Dock", "coreaudiod"], ["coreaudiod"]])
        #expect(probe.states == [.restarting, .restarting])
        #expect(store.restarting.isEmpty)
        #expect(results.map(\.service) == [dock, audio])
    }

    @Test func missingWinsOverRestarting() throws {
        let dock = try service("Dock")
        #expect(RowState(dock, availability: .notRunning, isRestarting: true) == .restarting)
        #expect(RowState(dock, availability: .missing, isRestarting: true) == .missing)
    }

    @Test func aServiceAlreadyRestartingIsNotRestartedAgain() async throws {
        let dock = try service("Dock"), probe = Probe()
        let store = await makeStore { _ in await probe.restartAgain(dock); return .restarted }
        probe.store = store
        #expect(await store.restart([dock]).count == 1)
        #expect(probe.nestedResults == 0)
    }

    @Test func failuresAreReported() async throws {
        let store = await makeStore { $0.id == "Dock" ? .failed(.didNotStop) : .startsWhenNeeded }
        let results = await store.restart([try service("Dock"), try service("coreaudiod")])
        #expect(results.map(\.outcome) == [.failed(.didNotStop), .startsWhenNeeded])
    }

    // MARK: - Scanning
    @Test func scanBringsTheHelperStatus() async {
        let store = RestartStore(catalog: catalog, service: StubService(states: [:], helper: .requiresApproval), loginItem: StubLoginItem())
        #expect(store.helper == .notRegistered)
        await store.refresh()
        #expect(store.helper == .requiresApproval)
    }

    /// The menu was opened twice quickly. The answer to the first question must not replace the second one's.
    @Test func olderScanDoesNotOverwriteANewerOne() async throws {
        let answers = Answers([["Dock": .notRunning], ["Dock": .ready]])
        let store = RestartStore(catalog: catalog, service: SequenceService(answers: answers), loginItem: StubLoginItem())
        async let slow: Void = store.refresh()
        await answers.waitUntilAsked()
        await store.refresh()
        await answers.release()
        await slow
        #expect(try store.rowState(of: service("Dock")) == .ready)
    }

    @Test func availabilityIsReadAgainAfterARestart() async throws {
        let counter = Counter()
        let ready = Dictionary(uniqueKeysWithValues: catalog.services.map { ($0.id, Availability.ready) })
        let store = RestartStore(catalog: catalog, service: StubService(states: ready, onScan: { await counter.add() }), loginItem: StubLoginItem())
        await store.refresh()
        _ = await store.restart([try service("Dock")])
        #expect(await counter.value == 2)
    }

    @Test func approvalIsAskedOfTheServiceAndTheStatusReadAgain() async {
        let counter = Counter()
        let store = RestartStore(catalog: catalog, service: StubService(states: [:], onApproval: { await counter.add() }), loginItem: StubLoginItem())
        await store.requestHelperApproval()
        #expect(await counter.value == 1)
        #expect(store.helper == .enabled)
    }

    // MARK: - Open at Login
    @Test func openAtLoginFollowsTheSystem() async throws {
        let store = RestartStore(catalog: catalog, service: StubService(states: [:]), loginItem: StubLoginItem())
        try await store.setOpensAtLogin(true)
        #expect(store.opensAtLogin)
        try await store.setOpensAtLogin(false)
        #expect(!store.opensAtLogin)
    }

    @Test func failedOpenAtLoginIsReportedAndNotShownAsOn() async {
        let store = RestartStore(catalog: catalog, service: StubService(states: [:]), loginItem: StubLoginItem(error: Refused()))
        await #expect(throws: Refused.self) { try await store.setOpensAtLogin(true) }
        #expect(!store.opensAtLogin)
    }

    // MARK: - Confirmation
    @Test func disruptiveServiceIsConfirmedOnce() async throws {
        let store = await makeStore(), finder = try service("Finder")
        #expect(store.needsConfirmation(finder))
        store.confirm(finder)
        #expect(!store.needsConfirmation(finder))
        #expect(try !store.needsConfirmation(service("Dock")))
    }

    @Test func serviceOutsideTheCatalogIsConfirmedEveryTime() async {
        let store = await makeStore(), other = Service.other(id: "syncdefaultsd", risk: .safe)
        store.confirm(other)
        #expect(store.needsConfirmation(other))
    }
}

// MARK: - Test doubles
private struct StubService: RestartService {
    var states: [String: Availability]
    var onRestart: @Sendable (Service) async -> RestartOutcome = { _ in .restarted }

    var helper = HelperStatus.enabled
    var onScan: @Sendable () async -> Void = {}
    var onApproval: @Sendable () async -> Void = {}

    func scan() async -> ServiceSnapshot {
        await onScan()
        return ServiceSnapshot(availability: states, helper: helper)
    }
    func search(_ query: String) -> [Service] { [] }
    func restart(_ service: Service) async -> RestartOutcome { await onRestart(service) }
    func requestHelperApproval() async { await onApproval() }
}

private actor StubLoginItem: LoginItemService {
    var isOn = false
    var error: (any Error)?

    init(error: (any Error)? = nil) { self.error = error }

    func isEnabled() -> Bool { isOn }
    func setEnabled(_ isEnabled: Bool) throws {
        if let error { throw error }
        isOn = isEnabled
    }
}

private struct Refused: Error {}

/// Looks at the store while a restart is in flight.
@MainActor
private final class Probe {
    weak var store: RestartStore?
    var seen: [Set<String>] = []
    var states: [RowState?] = []
    var nestedResults: Int?

    func record(_ service: Service) {
        seen.append(store?.restarting ?? [])
        states.append(store?.rowState(of: service))
    }

    func restartAgain(_ service: Service) async { nestedResults = await store?.restart([service]).count }
}

private actor Counter {
    var value = 0
    func add() { value += 1 }
}

/// Answers each scan with the next entry. The first scan waits until it is released.
private actor Answers {
    private var answers: [[String: Availability]]
    private var asked = 0
    private var held: CheckedContinuation<Void, Never>?
    private var askedWaiter: CheckedContinuation<Void, Never>?

    init(_ answers: [[String: Availability]]) { self.answers = answers }

    func next() async -> [String: Availability] {
        let answer = answers[asked]
        asked += 1
        if asked == 1 {
            askedWaiter?.resume()
            await withCheckedContinuation { held = $0 }
        }
        return answer
    }

    func waitUntilAsked() async {
        if asked == 0 { await withCheckedContinuation { askedWaiter = $0 } }
    }

    func release() { held?.resume() }
}

private struct SequenceService: RestartService {
    let answers: Answers
    func scan() async -> ServiceSnapshot { ServiceSnapshot(availability: await answers.next(), helper: .enabled) }
    func search(_ query: String) -> [Service] { [] }
    func restart(_ service: Service) async -> RestartOutcome { .restarted }
    func requestHelperApproval() async {}
}
