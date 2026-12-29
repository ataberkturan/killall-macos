import AppKit

// MARK: - NSTextField Extension
extension NSTextField {
    // MARK: - Methods
    static func menuLabel(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = .labelColor) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        label.lineBreakMode = .byTruncatingTail
        label.setAccessibilityElement(false)
        return label
    }
}
