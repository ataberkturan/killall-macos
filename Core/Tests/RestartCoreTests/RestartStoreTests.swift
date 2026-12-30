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
        updates: StubUpdates? = nil,
        restart: @escaping @Sendable (Service) async -> RestartOutcome = { _ in .restarted }
    ) async -> RestartStore {
        let ready = Dictionary(uniqueKeysWithValues: catalog.services.map { ($0.id, Availability.ready) })
        let stub = StubService(states: ready.merging(changes) { $1 }, onRestart: restart)
        let store = RestartStore(catalog: catalog, service: stub, loginItem: StubLoginItem(), updates: updates)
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

    // MARK: - Changes
    /// Several changes, because the watching has to start again after each one.
    @Test(.timeLimit(.minutes(1))) func changesStartWithTheCurrentValueAndFollowEveryLaterOne() async throws {
        let store = await makeStore()
        var changes = store.changes(of: { $0.opensAtLogin }).makeAsyncIterator()
        #expect(await changes.next() == false)
        for isOn in [true, false, true] {
            try await store.setOpensAtLogin(isOn)
            #expect(await changes.next() == isOn)
        }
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

    /// Whoever awaited `refresh()` acts on the store right after it, so its own answer has to be there even when another
    /// look has started in the meantime. The onboarding once said the helper couldn't be added because of this.
    @Test func aScanIsNotDroppedBecauseANewerOneIsStillRunning() async throws {
        let answers = Answers([["Dock": .ready], ["Dock": .notRunning]], holding: 2)
        let store = RestartStore(catalog: catalog, service: SequenceService(answers: answers), loginItem: StubLoginItem())
        async let first: Void = store.refresh()
        await answers.waitUntilAsked(1)
        async let second: Void = store.refresh()
        await answers.waitUntilAsked(2)
        await answers.release(1)
        await first
        #expect(try store.rowState(of: service("Dock")) == .ready)
        await answers.release(2)
        await second
        #expect(try store.rowState(of: service("Dock")) == .notRunning)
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

    @Test func renewingTheRegistrationReadsTheStatusAgain() async {
        let counter = Counter()
        let store = RestartStore(catalog: catalog, service: StubService(states: [:], onApproval: { await counter.add() }), loginItem: StubLoginItem())
        await store.renewHelperRegistration()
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

    @Test(arguments: [false, true])
    func openAtLoginThatNeedsApprovalIsOffAndSaysWhy(macOSReportsAnError: Bool) async {
        let item = StubLoginItem(error: macOSReportsAnError ? Refused() : nil, blocked: true)
        let store = RestartStore(catalog: catalog, service: StubService(states: [:]), loginItem: item)
        await #expect(throws: LoginItemError.requiresApproval) { try await store.setOpensAtLogin(true) }
        #expect(!store.opensAtLogin)
        #expect(store.loginItem == .requiresApproval)
    }

    // MARK: - Helper status
    @Test func helperStatusIsReadWithoutAScan() async {
        let scans = Counter()
        let store = RestartStore(catalog: catalog, service: StubService(states: [:], helper: .notRegistered, onScan: { await scans.add() }),
                                 loginItem: StubLoginItem())
        await store.refreshHelperStatus()
        #expect(await scans.value == 0)
    }

    /// Which rows can be restarted depends on it.
    @Test func aChangedHelperStatusScansAgain() async {
        let scans = Counter()
        let store = RestartStore(catalog: catalog, service: StubService(states: [:], helper: .enabled, onScan: { await scans.add() }),
                                 loginItem: StubLoginItem())
        await store.refreshHelperStatus()
        #expect(store.helper == .enabled)
        #expect(await scans.value == 1)
    }

    // MARK: - Updates
    @Test func storeShowsTheVersionThatWasFound() async {
        let updates = StubUpdates(), store = await makeStore(updates: updates)
        #expect(store.canUpdate && store.availableVersion == nil)
        updates.onVersionChange("0.2")
        #expect(store.availableVersion == "0.2")
        updates.onVersionChange(nil) // skipped or withdrawn
        #expect(store.availableVersion == nil)
    }

    @Test func checkingAsksTheUpdateService() async {
        let updates = StubUpdates(), store = await makeStore(updates: updates)
        store.checkForUpdates()
        #expect(updates.checks == 1)
    }

    @Test func copyWithoutUpdatesCanNotCheck() async {
        let store = await makeStore()
        #expect(!store.canUpdate)
        store.checkForUpdates()
        #expect(store.availableVersion == nil)
    }

    @Test func updateInstallsAtOnceWhenNothingHoldsIt() async {
        let updates = StubUpdates(), store = await makeStore(updates: updates)
        var installed = 0
        updates.onInstall { installed += 1 }
        #expect(installed == 1)
        await store.holdingUpdates {}
        #expect(installed == 1)
    }

    /// Quitting in the middle would lose the restarts that are left and the alert about them.
    @Test(.timeLimit(.minutes(1))) func updateWaitsForTheLastOfOverlappingHolds() async {
        let updates = StubUpdates(), store = await makeStore(updates: updates)
        let firstGate = Gate(), secondGate = Gate()
        var installed = 0
        async let first: Void = store.holdingUpdates { await firstGate.pass() }
        async let second: Void = store.holdingUpdates { await secondGate.pass() }
        await firstGate.waitUntilReached()
        await secondGate.waitUntilReached()

        updates.onInstall { installed += 1 }
        #expect(installed == 0)
        await firstGate.open()
        await first
        #expect(installed == 0)
        await secondGate.open()
        await second
        #expect(installed == 1)

        await store.holdingUpdates {}
        #expect(installed == 1)
    }

    /// Cancel in the confirmation.
    @Test func actionThatRestartsNothingReleasesTheUpdateToo() async {
        let updates = StubUpdates(), store = await makeStore(updates: updates)
        var installed = 0
        await store.holdingUpdates {
            updates.onInstall { installed += 1 }
            #expect(installed == 0)
        }
        #expect(installed == 1)
    }

    /// The installer's quit arrives a moment after the installation was released, and a restart can begin in between.
    @Test(.timeLimit(.minutes(1))) func quitOfAReleasedUpdateWaitsForTheLastHold() async {
        let updates = StubUpdates(), store = await makeStore(updates: updates)
        let firstGate = Gate(), secondGate = Gate()
        var quits = 0
        #expect(!store.isInstalling)
        updates.onInstall {}
        #expect(store.isInstalling)
        #expect(!store.holdsQuit { quits += 1 }) // nothing to wait for

        async let first: Void = store.holdingUpdates { await firstGate.pass() }
        async let second: Void = store.holdingUpdates { await secondGate.pass() }
        await firstGate.waitUntilReached()
        await secondGate.waitUntilReached()
        #expect(store.holdsQuit { quits += 1 })
        #expect(store.holdsQuit { quits += 1 }) // asked twice, still one quit
        await firstGate.open()
        await first
        #expect(quits == 0)
        await secondGate.open()
        await second
        #expect(quits == 1)

        #expect(!store.holdsQuit { quits += 1 }) // the quit that was resumed goes through
        await store.holdingUpdates {}
        #expect(quits == 1)
    }

    /// A renewal takes the helper out and registers it again. A quit in between would leave it out.
    @Test(.timeLimit(.minutes(1)), arguments: [true, false])
    func updateWaitsForTheHelpersRegistration(isRenewal: Bool) async {
        let updates = StubUpdates(), gate = Gate()
        let service = StubService(states: [:], onApproval: { await gate.pass() })
        let store = RestartStore(catalog: catalog, service: service, loginItem: StubLoginItem(), updates: updates)
        var installed = 0
        async let request: Void = isRenewal ? store.renewHelperRegistration() : store.requestHelperApproval()
        await gate.waitUntilReached()
        updates.onInstall { installed += 1 }
        #expect(installed == 0)
        await gate.open()
        await request
        #expect(installed == 1)
    }

    /// Quit in the menu and logging out. An installation that still waits doesn't change that.
    @Test func quitWithoutAReleasedUpdateIsNeverHeld() async {
        let updates = StubUpdates(), store = await makeStore(updates: updates)
        var quits = 0
        #expect(!store.holdsQuit { quits += 1 })
        await store.holdingUpdates {
            #expect(!store.holdsQuit { quits += 1 })
            updates.onInstall {}
            #expect(!store.isInstalling)
            #expect(!store.holdsQuit { quits += 1 })
        }
        #expect(quits == 0)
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
    func helperStatus() async -> HelperStatus { helper }
    func requestHelperApproval() async { await onApproval() }
    func renewHelperRegistration() async { await onApproval() }
}

private actor StubLoginItem: LoginItemService {
    var isOn = false
    var error: (any Error)?

    /// Turned off in System Settings.
    let isBlocked: Bool

    init(error: (any Error)? = nil, blocked: Bool = false) {
        self.error = error
        isBlocked = blocked
    }

    func status() -> LoginItemStatus { isBlocked ? .requiresApproval : isOn ? .enabled : .disabled }
    func openSettings() {}
    func setEnabled(_ isEnabled: Bool) throws {
        if let error { throw error }
        isOn = isEnabled
    }
}

private struct Refused: Error {}

@MainActor
private final class StubUpdates: UpdateService {
    var onVersionChange: (String?) -> Void = { _ in }
    var onInstall: (@escaping @MainActor () -> Void) -> Void = { _ in }
    var checks = 0
    func checkForUpdates() { checks += 1 }
}

/// Holds a restart until it is opened.
private actor Gate {
    private var held: CheckedContinuation<Void, Never>?
    private var waiter: CheckedContinuation<Void, Never>?

    func pass() async {
        await withCheckedContinuation {
            held = $0
            waiter?.resume()
            waiter = nil
        }
    }

    func waitUntilReached() async {
        if held == nil { await withCheckedContinuation { waiter = $0 } }
    }

    func open() {
        held?.resume()
        held = nil
    }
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

private actor Counter {
    var value = 0
    func add() { value += 1 }
}

/// Answers each scan with the next entry. The first `holding` scans wait until they are released, by number from 1.
private actor Answers {
    private let answers: [[String: Availability]]
    private let holding: Int
    private var asked = 0
    private var held: [Int: CheckedContinuation<Void, Never>] = [:]
    private var askedWaiter: (count: Int, continuation: CheckedContinuation<Void, Never>)?

    init(_ answers: [[String: Availability]], holding: Int = 1) {
        self.answers = answers
        self.holding = holding
    }

    func next() async -> [String: Availability] {
        asked += 1
        let number = asked
        if number <= holding {
            await withCheckedContinuation { continuation in
                held[number] = continuation
                if let waiter = askedWaiter, waiter.count <= asked {
                    askedWaiter = nil
                    waiter.continuation.resume()
                }
            }
        }
        return answers[number - 1]
    }

    func waitUntilAsked(_ count: Int = 1) async {
        if asked < count { await withCheckedContinuation { askedWaiter = (count, $0) } }
    }

    func release(_ number: Int = 1) { held.removeValue(forKey: number)?.resume() }
}

private struct SequenceService: RestartService {
    let answers: Answers
    func scan() async -> ServiceSnapshot { ServiceSnapshot(availability: await answers.next(), helper: .enabled) }
    func search(_ query: String) -> [Service] { [] }
    func restart(_ service: Service) async -> RestartOutcome { .restarted }
    func helperStatus() async -> HelperStatus { .enabled }
    func requestHelperApproval() async {}
    func renewHelperRegistration() async {}
}
