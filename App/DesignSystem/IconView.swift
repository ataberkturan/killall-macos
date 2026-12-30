import AppKit

/// An SF Symbol on a rounded, colored square.
final class IconView: NSView {
    // MARK: - Properties
    private let color: NSColor
    override var wantsUpdateLayer: Bool { true }

    // MARK: - Initialization
    init(symbol: String, color: NSColor, symbolColor: NSColor = .white, size: CGFloat) {
        self.color = color
        super.init(frame: NSRect(x: 0, y: 0, width: size, height: size))
        wantsLayer = true
        let image = NSImageView(frame: bounds)
        image.image = .centeredSymbol(symbol, size: size)
        image.contentTintColor = symbolColor
        image.imageScaling = .scaleNone
        addSubview(image)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: - Methods
    override func updateLayer() {
        layer?.cornerRadius = bounds.width * 0.28
        layer?.cornerCurve = .continuous
        layer?.backgroundColor = color.cgColor
        // Keeps a white icon visible on a light background and a black one on a dark background.
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor.separatorColor.cgColor
    }
}
