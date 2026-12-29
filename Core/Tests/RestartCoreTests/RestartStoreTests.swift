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
    ) -> RestartStore {
        let ready = Dictionary(uniqueKeysWithValues: catalog.services.map { ($0.id, Availability.ready) })
        let stub = StubService(states: ready.merging(changes) { $1 }, onRestart: restart)
        let store = RestartStore(catalog: catalog, service: stub)
        store.refresh()
        return store
    }

    // MARK: - Row state
    @Test func unknownServiceIsNotRunning() throws {
        let store = RestartStore(catalog: catalog, service: StubService(states: [:]))
        store.refresh()
        #expect(try store.rowState(of: service("Dock")) == .notRunning)
        #expect(!store.isEnabled(.restartAll(.interface)))
    }

    @Test(arguments: [Availability.notRunning, .missing])
    func unavailableServiceIsDisabled(_ value: Availability) throws {
        #expect(try !makeStore(changing: ["Dock": value]).isEnabled(.service(service("Dock"))))
    }

    /// Choosing it leads to the one-time approval, so it has to be activatable.
    @Test func serviceThatNeedsApprovalCanBeChosenButIsNotInRestartAll() throws {
        let dock = try service("Dock"), store = makeStore(changing: ["Dock": .needsHelper])
        #expect(store.rowState(of: dock) == .needsHelper)
        #expect(store.isEnabled(.service(dock)))
        #expect(!store.restartAllTargets(in: .interface).contains(dock))
    }

    @Test func lockedServiceIsNeverEnabledOrRestarted() async {
        let locked = Service.other(id: "WindowServer", risk: .locked)
        let store = makeStore(changing: ["WindowServer": .ready])
        #expect(locked.category == nil)
        #expect(store.rowState(of: locked) == .locked)
        #expect(!store.isEnabled(.service(locked)))
        #expect(await store.restart([locked]).isEmpty)
    }

    @Test func restartAllCoversOnlyReadySafeServices() {
        let targets = makeStore().restartAllTargets(in: .interface).map(\.id)
        #expect(targets.contains("Dock"))
        #expect(!targets.contains("Finder"))
    }

    @Test func navigationIsAlwaysEnabled() {
        #expect(makeStore().isEnabled(.back))
        #expect(makeStore().isEnabled(.category(.audio)))
    }

    // MARK: - Restarting
    @Test func servicesAreRestartingUntilEachOneEnds() async throws {
        let probe = Probe()
        let store = makeStore { service in await probe.record(service); return .restarted }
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
        let store = makeStore { _ in await probe.restartAgain(dock); return .restarted }
        probe.store = store
        #expect(await store.restart([dock]).count == 1)
        #expect(probe.nestedResults == 0)
    }

    @Test func failuresAreReported() async throws {
        let store = makeStore { $0.id == "Dock" ? .failed(.didNotStop) : .startsWhenNeeded }
        let results = await store.restart([try service("Dock"), try service("coreaudiod")])
        #expect(results.map(\.outcome) == [.failed(.didNotStop), .startsWhenNeeded])
    }

    // MARK: - Confirmation
    @Test func disruptiveServiceIsConfirmedOnce() throws {
        let store = makeStore(), finder = try service("Finder")
        #expect(store.needsConfirmation(finder))
        store.confirm(finder)
        #expect(!store.needsConfirmation(finder))
        #expect(try !store.needsConfirmation(service("Dock")))
    }

    @Test func serviceOutsideTheCatalogIsConfirmedEveryTime() {
        let store = makeStore(), other = Service.other(id: "syncdefaultsd", risk: .safe)
        store.confirm(other)
        #expect(store.needsConfirmation(other))
    }
}

// MARK: - Test doubles
private struct StubService: RestartService {
    var states: [String: Availability]
    var onRestart: @Sendable (Service) async -> RestartOutcome = { _ in .restarted }

    func availability() -> [String: Availability] { states }
    func search(_ query: String) -> [Service] { [] }
    func restart(_ service: Service) async -> RestartOutcome { await onRestart(service) }
}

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
