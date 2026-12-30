import AppKit

final class CategoryTile: ChoiceView {
    // MARK: - Properties
    static let height: CGFloat = 70

    private let icon: IconView
    private let name: NSTextField
    override var showsSelectionRing: Bool { true }
    override var cornerRadius: CGFloat { 14 }
    override var fillColor: NSColor? { isSelected ? .secondarySystemFill : .quaternarySystemFill }

    // MARK: - Initialization
    init(_ style: CategoryStyle) {
        icon = IconView(symbol: style.symbol, color: style.color, symbolColor: style.symbolColor, size: 30)
        name = .menuLabel(style.tileName, size: 11, weight: .medium)
        name.alignment = .center
        super.init(isEnabled: true, label: style.fullName, help: nil)
        addSubview(icon)
        addSubview(name)
    }

    // MARK: - Methods
    override func layout() {
        super.layout()
        let textHeight = name.fittingSize.height
        let top = (bounds.height - 30 - 6 - textHeight) / 2
        icon.setFrameOrigin(NSPoint(x: (bounds.width - 30) / 2, y: top))
        name.frame = NSRect(x: 2, y: top + 36, width: bounds.width - 4, height: textHeight)
    }
}
