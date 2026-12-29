import AppKit

/// The menu's first row. The field takes the keyboard as soon as the menu opens.
final class SearchFieldView: NSView {
    // MARK: - Properties
    let field = NSSearchField()

    // MARK: - Initialization
    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: MenuContentView.width, height: 44))
        field.controlSize = .large
        field.font = .systemFont(ofSize: 14)
        field.focusRingType = .none
        field.placeholderString = String(localized: "Search or Describe a Problem")
        field.setAccessibilityLabel(String(localized: "Search Services"))
        let height = field.fittingSize.height
        field.frame = NSRect(x: 10, y: (bounds.height - height) / 2, width: bounds.width - 20, height: height)
        field.autoresizingMask = .width
        addSubview(field)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: - Methods
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { takeKeyboard() }
    }

    /// Typing always goes to the search field. Keeps the text and puts the insertion point at its end.
    func takeKeyboard() {
        // The menu moves the focus right after this, and the run loop is in event tracking mode while it is open.
        RunLoop.main.perform(inModes: [.eventTracking, .default]) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.field.currentEditor() == nil else { return }
                self.window?.makeFirstResponder(self.field)
                self.field.currentEditor()?.selectedRange = NSRange(location: self.field.stringValue.utf16.count, length: 0)
            }
        }
    }
}
