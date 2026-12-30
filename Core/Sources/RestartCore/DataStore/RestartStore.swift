import Observation

/// The app's single source of truth: which services can be restarted, which ones are being restarted
/// and which ones the person has already confirmed.
@MainActor
@Observable
public final class RestartStore {
    // MARK: - Properties
    /// Ids of services with a restart in flight.
    public private(set) var restarting: Set<String> = []
    /// As of the last scan, by service id.
    public private(set) var availability: [String: Availability] = [:]
    public private(set) var helper: HelperStatus = .notRegistered
    public private(set) var loginItem = LoginItemStatus.disabled
    public var opensAtLogin: Bool { loginItem == .enabled }
    /// A newer version of the app, as people see it.
    public private(set) var availableVersion: String?
    /// False for copies that can't be updated.
    public var canUpdate: Bool { updates != nil }
    /// How many actions an update has to wait for. See `holdingUpdates`.
    private var holds = 0
    /// An installation has been released. The quit that follows belongs to it.
    public private(set) var isInstalling = false
    /// The installation, or the quit it causes, that waits for the last hold.
    private var waiting: (@MainActor () -> Void)?
    private var confirmed: Set<String> = []
    private var scans = 0
    /// The number of the scan the state above comes from.
    private var shownScan = 0
    private let catalog: Catalog
    private let service: any RestartService
    private let loginItemService: any LoginItemService
    private let updates: (any UpdateService)?

    // MARK: - Initialization
    public init(catalog: Catalog, service: any RestartService, loginItem: any LoginItemService,
                updates: (any UpdateService)? = nil) {
        self.catalog = catalog
        self.service = service
        loginItemService = loginItem
        self.updates = updates
        updates?.onVersionChange = { [weak self] in self?.availableVersion = $0 }
        updates?.onInstall = { [weak self] in self?.install($0) }
    }

    // MARK: - Methods
    /// Looks at the Mac again. The menu opens on the previous answer and redraws when this one arrives.
    public func refresh() async {
        scans += 1
        let scan = scans
        async let snapshot = service.scan()
        async let login = loginItemService.status()
        let (newSnapshot, newLogin) = await (snapshot, login)
        // Only an older answer is dropped. One that is merely about to be replaced counts: the caller reads the store next.
        guard scan > shownScan else { return }
        shownScan = scan
        // Assigning an equal value would still redraw the open menu.
        if availability != newSnapshot.availability { availability = newSnapshot.availability }
        if helper != newSnapshot.helper { helper = newSnapshot.helper }
        if loginItem != newLogin { loginItem = newLogin }
    }

    public func rowState(of service: Service) -> RowState {
        RowState(service, availability: availability[service.id] ?? .notRunning, isRestarting: restarting.contains(service.id))
    }

    /// A service that needs the helper is enabled, because choosing it asks for the approval.
    public func isEnabled(_ choice: MenuChoice) -> Bool {
        switch choice {
        case .service(let service): [.ready, .needsHelper].contains(rowState(of: service))
        case .restartAll(let category): !restartAllTargets(in: category).isEmpty
        case .category, .back: true
        }
    }

    public func restartAllTargets(in category: ServiceCategory) -> [Service] {
        catalog.services(in: category).filter { $0.risk == .safe && rowState(of: $0) == .ready }
    }

    /// Disruptive services ask once per launch. Services outside the catalog ask every time.
    public func needsConfirmation(_ service: Service) -> Bool {
        service.category == nil || (service.risk == .disruptive && !confirmed.contains(service.id))
    }

    public func confirm(_ service: Service) { confirmed.insert(service.id) }

    /// Restarts the services one after another. Any that isn't ready is left alone and has no result.
    public func restart(_ services: [Service]) async -> [RestartResult] {
        let targets = services.filter { rowState(of: $0) == .ready }
        guard !targets.isEmpty else { return [] }
        restarting.formUnion(targets.map(\.id))
        var results: [RestartResult] = []
        for target in targets {
            results.append(RestartResult(service: target, outcome: await service.restart(target)))
            restarting.remove(target.id)
        }
        await refresh()
        return results
    }

    /// Asks only for the helper's status, cheap enough to do every second. The Mac is looked at again when it changed,
    /// because which services can be restarted depends on it.
    public func refreshHelperStatus() async {
        if await service.helperStatus() != helper { await refresh() }
    }

    public func requestHelperApproval() async {
        await holdingUpdates {
            await service.requestHelperApproval()
            await refresh()
        }
    }

    /// Call it when someone may have turned the helper on again in System Settings. The helper is taken out and registered
    /// anew, so an update that quit the app in between would leave it out.
    public func renewHelperRegistration() async {
        await holdingUpdates {
            await service.renewHelperRegistration()
            await refreshHelperStatus()
        }
    }

    /// Throws `LoginItemError.requiresApproval` when it is turned off in System Settings, whatever error macOS gave.
    public func setOpensAtLogin(_ isEnabled: Bool) async throws {
        var failure: (any Error)?
        do {
            try await loginItemService.setEnabled(isEnabled)
        } catch {
            failure = error
        }
        await refresh()
        if isEnabled, loginItem == .requiresApproval { throw LoginItemError.requiresApproval }
        if let failure { throw failure }
    }

    public func openLoginItemSettings() async { await loginItemService.openSettings() }

    public func checkForUpdates() { updates?.checkForUpdates() }

    /// Runs something an update must not cut off: what a choice in the menu starts, with its confirmation and its result, a
    /// change of the helper's registration or of Open at Login. An update waits until it is over.
    public func holdingUpdates(_ action: () async -> Void) async {
        holds += 1
        await action()
        holds -= 1
        guard holds == 0, let next = waiting else { return }
        waiting = nil
        next()
    }

    /// Whether a quit has to wait. Only an update that was released is held: Quit in the menu and logging out are not.
    /// `resume` runs once the last hold is over.
    public func holdsQuit(until resume: @escaping @MainActor () -> Void) -> Bool {
        guard isInstalling, holds > 0 else { return false }
        waiting = resume
        return true
    }

    /// Installing quits the app, which must not cut off a restart or the alert about it. The quit comes a moment later,
    /// from another process, so `holdsQuit` covers what begins in between.
    private func install(_ install: @escaping @MainActor () -> Void) {
        let release: @MainActor () -> Void = { [weak self] in
            self?.isInstalling = true
            install()
        }
        if holds == 0 { release() } else { waiting = release }
    }
}
