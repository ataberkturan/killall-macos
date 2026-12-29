import Foundation

public enum RiskLevel: String, Codable, Sendable { case safe, disruptive, locked }

/// The menu's categories, in the order their tiles appear.
public enum ServiceCategory: String, Codable, CaseIterable, Sendable {
    case interface, notifications, audio, bluetooth, network, airdrop, camera, spotlight
    case icloud, photos, messages, keyboard, siri, previews, location, backup
}

public struct Service: Codable, Hashable, Identifiable, Sendable {
    /// The process name, for example "coreaudiod".
    public let id: String
    public let name: String
    public let summary: String
    /// What people might type when this service misbehaves.
    public let problems: [String]
    /// Nil for a running macOS service that is not in the catalog.
    public let category: ServiceCategory?
    public let risk: RiskLevel
    /// What a restart interrupts. Present exactly when `risk` is `.disruptive`.
    public let interruption: String?

    /// A service found on this Mac that the catalog doesn't describe. It is known only by its process name.
    public static func other(id: String, risk: RiskLevel) -> Service {
        Service(id: id, name: id, summary: "", problems: [], category: nil, risk: risk, interruption: nil)
    }
}

/// Whether a service can be restarted right now.
public enum Availability: Equatable, Sendable { case ready, needsHelper, notRunning, missing }
