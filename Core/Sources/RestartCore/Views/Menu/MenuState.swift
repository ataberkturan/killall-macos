import Foundation

public enum MenuChoice: Hashable, Sendable {
    case service(Service), category(ServiceCategory), restartAll(ServiceCategory), back
}

public enum MenuScreen: Equatable, Sendable { case home, category(ServiceCategory), results(String) }

/// `next` and `previous` visit every choice in order. The others follow the layout.
public enum MenuMove: Sendable { case up, down, left, right, next, previous }

/// The menu's own state: which screen it shows and what is selected. It lives here rather than next to the
/// view so that it can be tested without AppKit. State of the services belongs to `RestartStore`.
public struct MenuState: Sendable {
    // MARK: - Properties
    public static let tileColumns = 4

    private let catalog: Catalog
    private let search: @Sendable (String) -> [Service]

    public private(set) var screen: MenuScreen = .home
    /// Everything that can be selected, in drawing order.
    public private(set) var choices: [MenuChoice] = []
    public private(set) var selection: Int?

    // MARK: - Initialization
    public init(catalog: Catalog, search: @escaping @Sendable (String) -> [Service]) {
        self.catalog = catalog
        self.search = search
        reset()
    }

    // MARK: - Methods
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

    /// Returns false when there is nothing to select in that direction.
    @discardableResult
    public mutating func move(_ move: MenuMove) -> Bool {
        guard !choices.isEmpty else { return false }
        guard let current = selection else {
            guard move == .down || move == .next else { return false }
            selection = 0
            return true
        }
        let firstTile = choices.firstIndex { if case .category = $0 { true } else { false } }
        let target: Int
        if move == .next || move == .previous {
            target = move == .next ? current + 1 : current - 1
        } else if let firstTile, current >= firstTile {
            target = switch move {
            case .left: current == firstTile ? current : current - 1
            case .right, .next: current + 1
            case .down: current + Self.tileColumns
            case .previous: current - 1
            case .up: current - Self.tileColumns < firstTile ? firstTile - 1 : current - Self.tileColumns
            }
        } else {
            target = switch move {
            case .left, .right: current
            case .down, .next: current + 1
            case .up, .previous: current - 1
            }
        }
        guard target != current, choices.indices.contains(target) else { return false }
        selection = target
        return true
    }

    /// Goes one step back. Returns true when there is nothing left to go back from and the menu should close.
    public mutating func escape() -> Bool {
        if screen == .home { return true }
        reset()
        return false
    }
}
