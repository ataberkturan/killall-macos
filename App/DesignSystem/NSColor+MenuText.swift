import AppKit

// MARK: - NSColor Extension
extension NSColor {
    // MARK: - Properties
    /// For descriptions and headers, which say what a service fixes and why a row is disabled.
    /// `secondaryLabelColor` reaches only 3.6:1 on a dark menu.
    static let menuSecondaryText = NSColor(name: "menuSecondaryText") { _ in
        NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? .labelColor : .labelColor.withAlphaComponent(0.75)
    }
}
