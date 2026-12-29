import Foundation

public struct Catalog: Sendable {
    // MARK: - Properties
    public static let favorites = ["NotificationCenter", "coreaudiod", "bluetoothd", "Dock"]

    public let services: [Service]

    // MARK: - Initialization
    public init(services: [Service]) { self.services = services }

    // MARK: - Methods
    public static func bundled() throws -> Catalog {
        guard let url = Bundle.module.url(forResource: "Catalog", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return Catalog(services: try JSONDecoder().decode([Service].self, from: Data(contentsOf: url)))
    }

    public func service(id: String) -> Service? { services.first { $0.id == id } }

    public func services(in category: ServiceCategory) -> [Service] {
        services.filter { $0.category == category }
    }
}
