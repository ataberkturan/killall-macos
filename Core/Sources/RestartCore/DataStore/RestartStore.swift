import Observation

/// The app's single source of truth: which services can be restarted, which ones are being restarted
/// and which ones the person has already confirmed.
@MainActor
@Observable
public final class RestartStore {
    // MARK: - Properties
    /// Ids of services with a restart in flight.
    public private(set) var restarting: Set<String> = []
    private var availability: [String: Availability] = [:]
    private var confirmed: Set<String> = []
    private let catalog: Catalog
    private let service: any RestartService

    // MARK: - Initialization
    public init(catalog: Catalog, service: any RestartService) {
        self.catalog = catalog
        self.service = service
    }

    // MARK: - Methods
    public func refresh() { availability = service.availability() }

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
        restarting.formUnion(targets.map(\.id))
        var results: [RestartResult] = []
        for target in targets {
            results.append(RestartResult(service: target, outcome: await service.restart(target)))
            restarting.remove(target.id)
        }
        return results
    }
}
