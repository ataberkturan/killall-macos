import Foundation

public enum MenuChoice: Hashable, Sendable {
    case service(Service), category(ServiceCategory), restartAll(ServiceCategory), back
}

public enum MenuScreen: Equatable, Sendable { case home, category(ServiceCategory), results(String) }

public enum MenuMove: Sendable { case up, down, left, right }

public enum RowState: Equatable, Sendable { case ready, restarting, needsHelper, notRunning, missing, locked }

/// What the menu shows and what is selected. Drawing it is the app's job.
public struct MenuModel: Sendable {
    public static let tileColumns = 4

    private let catalog: Catalog
    private let search: @Sendable (String) -> [Service]

    public private(set) var screen: MenuScreen = .home
    /// Everything that can be selected, in drawing order.
    public private(set) var choices: [MenuChoice] = []
    public private(set) var selection: Int?
    /// By service id. A service without an entry is not running.
    public var availability: [String: Availability] = [:]
    /// Ids of services with a restart in flight.
    public var restarting: Set<String> = []

    public init(catalog: Catalog, search: @escaping @Sendable (String) -> [Service]) {
        self.catalog = catalog
        self.search = search
        reset()
    }

    public mutating func reset() {
        screen = .home
        choices = Catalog.favorites.compactMap(catalog.service(id:)).map(MenuChoice.service)
            + ServiceCategory.allCases.map(MenuChoice.category)
        selection = nil
    }

    public mutating func setQuery(_ text: String) {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return reset() }
        screen = .results(query)
        choices = search(query).map(MenuChoice.service)
        selection = choices.isEmpty ? nil : 0
    }

    public mutating func open(_ category: ServiceCategory) {
        screen = .category(category)
        choices = [.back] + catalog.services(in: category).map(MenuChoice.service) + [.restartAll(category)]
        selection = 1
    }

    public mutating func goBack() { reset() }

    public mutating func select(_ index: Int?) {
        selection = index.flatMap { choices.indices.contains($0) ? $0 : nil }
    }

    public mutating func move(_ move: MenuMove) {
        guard !choices.isEmpty else { return }
        guard let current = selection else {
            if move == .down { selection = 0 }
            return
        }
        let firstTile = choices.firstIndex { if case .category = $0 { true } else { false } }
        let target: Int
        if let firstTile, current >= firstTile {
            target = switch move {
            case .left: current == firstTile ? current : current - 1
            case .right: current + 1
            case .down: current + Self.tileColumns
            case .up: current - Self.tileColumns < firstTile ? firstTile - 1 : current - Self.tileColumns
            }
        } else {
            target = switch move {
            case .left, .right: current
            case .down: current + 1
            case .up: current - 1
            }
        }
        if choices.indices.contains(target) { selection = target }
    }

    /// Goes one step back. Returns true when there is nothing left to go back from and the menu should close.
    public mutating func escape() -> Bool {
        if screen == .home { return true }
        reset()
        return false
    }

    public func rowState(of service: Service) -> RowState {
        if service.risk == .locked { return .locked }
        let availability = availability[service.id] ?? .notRunning
        if availability == .missing { return .missing }
        if restarting.contains(service.id) { return .restarting }
        return switch availability {
        case .ready: .ready
        case .needsHelper: .needsHelper
        case .notRunning: .notRunning
        case .missing: .missing
        }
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
}
