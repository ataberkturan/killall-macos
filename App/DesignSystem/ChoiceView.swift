import AppKit

/// Something in the menu that can be pointed at, selected and pressed.
///
/// AppKit has no public way to highlight a menu item with a custom view, so rows and tiles draw
/// their own selection and report the pointer to their owner.
class ChoiceView: NSView {
    // MARK: - Properties
    var isSelected = false { didSet { if isSelected != oldValue { selectionChanged() } } }
    let isChoiceEnabled: Bool
    var onPoint: () -> Void = {}
    /// The mouse clicked it.
    var onClick: () -> Void = {}
    /// VoiceOver or another assistive app pressed it.
    var onPress: () -> Void = {}
    var fillColor: NSColor? { nil }
    /// Outlines the selection where the fill alone is too faint to see.
    var showsSelectionRing: Bool { false }
    var cornerRadius: CGFloat { 0 }
    override var isFlipped: Bool { true }
    // Runs again when the appearance changes, so the system colors resolve again too.
    override var wantsUpdateLayer: Bool { true }

    // MARK: - Initialization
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
        // The label and help already say everything the icon and texts show.
        setAccessibilityChildren([])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: - Methods
    func selectionChanged() {
        needsDisplay = true
        setAccessibilitySelected(isSelected)
    }

    override func updateLayer() {
        layer?.cornerRadius = cornerRadius
        layer?.cornerCurve = .continuous
        layer?.backgroundColor = fillColor?.cgColor
        layer?.borderWidth = showsSelectionRing && isSelected ? 2 : 0
        layer?.borderColor = NSColor.controlAccentColor.cgColor
    }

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
        if isChoiceEnabled, bounds.contains(convert(event.locationInWindow, from: nil)) { onClick() }
    }

    override func accessibilityPerformPress() -> Bool {
        guard isChoiceEnabled else { return false }
        onPress()
        return true
    }
}
