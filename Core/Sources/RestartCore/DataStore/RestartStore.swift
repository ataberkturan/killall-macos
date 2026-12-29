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
    public private(set) var opensAtLogin = false
    private var confirmed: Set<String> = []
    private var scans = 0
    private let catalog: Catalog
    private let service: any RestartService
    private let loginItem: any LoginItemService

    // MARK: - Initialization
    public init(catalog: Catalog, service: any RestartService, loginItem: any LoginItemService) {
        self.catalog = catalog
        self.service = service
        self.loginItem = loginItem
    }

    // MARK: - Methods
    /// Looks at the Mac again. The menu opens on the previous answer and redraws when this one arrives.
    public func refresh() async {
        scans += 1
        let scan = scans
        async let snapshot = service.scan()
        async let login = loginItem.isEnabled()
        let (newSnapshot, newLogin) = await (snapshot, login)
        // A scan that started later has already answered, or will.
        guard scan == scans else { return }
        // Assigning an equal value would still redraw the open menu.
        if availability != newSnapshot.availability { availability = newSnapshot.availability }
        if helper != newSnapshot.helper { helper = newSnapshot.helper }
        if opensAtLogin != newLogin { opensAtLogin = newLogin }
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

    public func requestHelperApproval() async {
        await service.requestHelperApproval()
        await refresh()
    }

    public func setOpensAtLogin(_ isEnabled: Bool) async throws {
        do {
            try await loginItem.setEnabled(isEnabled)
        } catch {
            await refresh()
            throw error
        }
        await refresh()
    }
}
