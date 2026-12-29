import AppKit

/// Something in the menu that can be pointed at, selected and pressed.
///
/// AppKit has no public way to highlight a menu item with a custom view, so rows and tiles draw
/// their own selection and report the pointer to their owner.
class ChoiceView: NSView {
    var isSelected = false { didSet { if isSelected != oldValue { selectionChanged() } } }
    let isChoiceEnabled: Bool
    var onPoint: () -> Void = {}
    var onPress: () -> Void = {}

    init(isEnabled: Bool, label: String, help: String?) {
        isChoiceEnabled = isEnabled
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(label)
        setAccessibilityHelp(help)
        setAccessibilityEnabled(isEnabled)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var fillColor: NSColor? { nil }
    var cornerRadius: CGFloat { 0 }

    func selectionChanged() {
        needsDisplay = true
        setAccessibilitySelected(isSelected)
    }

    // Runs again when the appearance changes, so the system colors resolve again too.
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        layer?.cornerRadius = cornerRadius
        layer?.cornerCurve = .continuous
        layer?.backgroundColor = fillColor?.cgColor
    }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) { onPoint() }
    override func mouseMoved(with event: NSEvent) { if !isSelected { onPoint() } }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if isChoiceEnabled, bounds.contains(convert(event.locationInWindow, from: nil)) { onPress() }
    }

    override func accessibilityPerformPress() -> Bool {
        guard isChoiceEnabled else { return false }
        onPress()
        return true
    }
}

/// A white symbol on a rounded, colored square.
final class IconView: NSView {
    private let color: NSColor

    init(symbol: String, color: NSColor, size: CGFloat) {
        self.color = color
        super.init(frame: NSRect(x: 0, y: 0, width: size, height: size))
        wantsLayer = true
        let image = NSImageView(frame: bounds)
        image.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        image.symbolConfiguration = .init(pointSize: size * 0.47, weight: .medium)
        image.contentTintColor = .white
        image.imageScaling = .scaleNone
        addSubview(image)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        layer?.cornerRadius = bounds.width * 0.28
        layer?.cornerCurve = .continuous
        layer?.backgroundColor = color.cgColor
    }
}

extension NSTextField {
    static func menuLabel(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = .labelColor) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        label.lineBreakMode = .byTruncatingTail
        label.setAccessibilityElement(false)
        return label
    }
}
