import AppKit

/// The category's name with a chevron. Pressing it goes back to the home screen.
final class BackHeader: ChoiceView {
    // MARK: - Properties
    static let height: CGFloat = 28

    private let chevron = NSImageView()
    private let name: NSTextField
    override var cornerRadius: CGFloat { 8 }
    override var fillColor: NSColor? { isSelected ? .quaternarySystemFill : nil }

    // MARK: - Initialization
    init(title: String) {
        name = .menuLabel(title, size: 12, weight: .semibold, color: .secondaryLabelColor)
        super.init(isEnabled: true, label: String(localized: "Back"), help: title)
        chevron.image = NSImage(systemSymbolName: "chevron.left", accessibilityDescription: nil)
        chevron.symbolConfiguration = .init(pointSize: 11, weight: .semibold)
        chevron.contentTintColor = .secondaryLabelColor
        chevron.setAccessibilityElement(false)
        addSubview(chevron)
        addSubview(name)
    }

    // MARK: - Methods
    override func layout() {
        super.layout()
        chevron.frame = NSRect(x: 6, y: (bounds.height - 14) / 2, width: 12, height: 14)
        let height = name.fittingSize.height
        name.frame = NSRect(x: 22, y: (bounds.height - height) / 2, width: bounds.width - 30, height: height)
    }
}
