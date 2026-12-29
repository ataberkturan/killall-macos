/// The menu's categories, in the order their tiles appear.
public enum ServiceCategory: String, Codable, CaseIterable, Sendable {
    case interface, notifications, audio, bluetooth, network, airdrop, camera, spotlight
    case icloud, photos, messages, keyboard, siri, previews, location, backup
}
