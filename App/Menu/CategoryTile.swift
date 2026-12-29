import AppKit

final class CategoryTile: ChoiceView {
    static let height: CGFloat = 70

    private let icon: IconView
    private let name: NSTextField

    init(_ style: CategoryStyle) {
        icon = IconView(symbol: style.symbol, color: style.color, size: 30)
        name = .menuLabel(style.tileName, size: 11, weight: .medium)
        name.alignment = .center
        super.init(isEnabled: true, label: style.fullName, help: nil)
        addSubview(icon)
        addSubview(name)
    }

    override var cornerRadius: CGFloat { 14 }
    override var fillColor: NSColor? { isSelected ? .secondarySystemFill : .quaternarySystemFill }

    override func layout() {
        super.layout()
        let textHeight = name.fittingSize.height
        let top = (bounds.height - 30 - 6 - textHeight) / 2
        icon.setFrameOrigin(NSPoint(x: (bounds.width - 30) / 2, y: top))
        name.frame = NSRect(x: 2, y: top + 36, width: bounds.width - 4, height: textHeight)
    }
}

/// The category's name with a chevron. Pressing it goes back to the home screen.
final class BackHeader: ChoiceView {
    static let height: CGFloat = 28

    private let chevron = NSImageView()
    private let name: NSTextField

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

    override var cornerRadius: CGFloat { 8 }
    override var fillColor: NSColor? { isSelected ? .quaternarySystemFill : nil }

    override func layout() {
        super.layout()
        chevron.frame = NSRect(x: 6, y: (bounds.height - 14) / 2, width: 12, height: 14)
        let height = name.fittingSize.height
        name.frame = NSRect(x: 22, y: (bounds.height - height) / 2, width: bounds.width - 30, height: height)
    }
}
