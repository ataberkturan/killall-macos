import AppKit
import RestartCore

/// How a category looks: its symbol, colors and names.
///
/// The colors follow the icon System Settings has for the same subject. iCloud, Photos, Messages and Backup follow Apple's
/// apps and services instead, and Previews has no counterpart.
struct CategoryStyle {
    // MARK: - Properties
    let tileName: String
    let fullName: String
    let symbol: String
    let color: NSColor
    var symbolColor: NSColor = .white

    /// For services outside the catalog.
    static let other = CategoryStyle(tileName: "", fullName: "", symbol: "gearshape", color: .systemGray)
}

// MARK: - ServiceCategory Extension
extension ServiceCategory {
    // MARK: - Properties
    var style: CategoryStyle {
        switch self {
        case .interface: .init(tileName: String(localized: "Interface"), fullName: String(localized: "Interface"), symbol: "dock.rectangle", color: .black)
        case .notifications: .init(tileName: String(localized: "Notifications"), fullName: String(localized: "Notifications & Widgets"), symbol: "bell.badge.fill", color: .systemRed)
        case .audio: .init(tileName: String(localized: "Audio"), fullName: String(localized: "Audio & Media"), symbol: "speaker.wave.3.fill", color: .systemPink)
        case .bluetooth: .init(tileName: String(localized: "Bluetooth"), fullName: String(localized: "Bluetooth & Devices"), symbol: "headphones", color: .systemBlue)
        case .network: .init(tileName: String(localized: "Network"), fullName: String(localized: "Network"), symbol: "wifi", color: .systemBlue)
        case .airdrop: .init(tileName: String(localized: "AirDrop"), fullName: String(localized: "AirDrop & Continuity"), symbol: "dot.radiowaves.left.and.right", color: .white, symbolColor: .systemBlue)
        case .camera: .init(tileName: String(localized: "Camera"), fullName: String(localized: "Camera & Display"), symbol: "camera.fill", color: .systemGray)
        case .spotlight: .init(tileName: String(localized: "Spotlight"), fullName: String(localized: "Spotlight"), symbol: "magnifyingglass", color: .systemGray)
        case .icloud: .init(tileName: String(localized: "iCloud"), fullName: String(localized: "iCloud & Accounts"), symbol: "icloud.fill", color: .white, symbolColor: .systemBlue)
        case .photos: .init(tileName: String(localized: "Photos"), fullName: String(localized: "Photos"), symbol: "photo.fill", color: .systemCyan)
        case .messages: .init(tileName: String(localized: "Messages"), fullName: String(localized: "Messages & Calls"), symbol: "message.fill", color: .systemGreen)
        case .keyboard: .init(tileName: String(localized: "Keyboard"), fullName: String(localized: "Keyboard, Clipboard & Fonts"), symbol: "keyboard.fill", color: .systemGray)
        case .siri: .init(tileName: String(localized: "Siri"), fullName: String(localized: "Siri & Intelligence"), symbol: Self.siriSymbol, color: .white, symbolColor: .black)
        case .previews: .init(tileName: String(localized: "Previews"), fullName: String(localized: "Caches & Previews"), symbol: "eye.fill", color: .systemIndigo)
        case .location: .init(tileName: String(localized: "Location"), fullName: String(localized: "Location, Calendar & Home"), symbol: "location.fill", color: .systemBlue)
        case .backup: .init(tileName: String(localized: "Backup"), fullName: String(localized: "Backup & Updates"), symbol: "clock.arrow.circlepath", color: .systemMint)
        }
    }

    /// macOS 15 has no Siri symbol.
    private static var siriSymbol: String {
        if #available(macOS 26, *) { "siri" } else { "sparkles" }
    }
}
