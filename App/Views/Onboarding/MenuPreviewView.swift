import AppKit
import RestartCore

/// A picture of the menu: "no sound" is typed and the services behind it appear. It takes no clicks or keys and restarts nothing.
final class MenuPreviewView: NSView {
    // MARK: - Properties
    private static let size = NSSize(width: 380, height: 208)
    private static let query = String(localized: "no sound")
    private let field = NSSearchField()
    private let rows: [ServiceRow]
    private var typing: Task<Void, Never>?

    // MARK: - Initialization
    init(services: [Service]) {
        rows = services.map { ServiceRow(.init($0, state: .ready)) }
        super.init(frame: NSRect(origin: .zero, size: Self.size))
        widthAnchor.constraint(equalToConstant: Self.size.width).isActive = true
        heightAnchor.constraint(equalToConstant: Self.size.height).isActive = true

        let glyph = NSImageView(frame: NSRect(x: (Self.size.width - 22) / 2, y: Self.size.height - 24, width: 22, height: 22))
        let image = NSImage(resource: .menuBarIcon)
        image.isTemplate = true
        glyph.image = image
        glyph.imageScaling = .scaleProportionallyUpOrDown
        glyph.contentTintColor = .labelColor

        let menu = NSBox(frame: NSRect(x: 0, y: 0, width: Self.size.width, height: 172))
        menu.boxType = .custom
        menu.titlePosition = .noTitle
        menu.contentViewMargins = .zero
        menu.cornerRadius = 20
        menu.fillColor = .quaternarySystemFill
        menu.borderColor = .separatorColor

        field.controlSize = .large
        field.font = .systemFont(ofSize: 14)
        field.isEditable = false
        field.isSelectable = false
        field.refusesFirstResponder = true
        let height = field.fittingSize.height
        field.frame = NSRect(x: 12, y: 172 - 14 - height, width: Self.size.width - 24, height: height)
        for (index, row) in rows.enumerated() {
            let y = field.frame.minY - 10 - ServiceRow.height * CGFloat(index + 1)
            row.frame = NSRect(x: 8, y: y, width: Self.size.width - 16, height: ServiceRow.height)
        }
        rows.first?.isSelected = true
        ([menu, glyph, field] + rows).forEach(addSubview)
        // The sentence below says what it shows. Its rows would look like buttons to VoiceOver and do nothing.
        setAccessibilityChildren([])
        showFinished()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: - Methods
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// With Reduce Motion the finished picture stays as it is.
    func play() {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        field.stringValue = ""
        rows.forEach { $0.alphaValue = 0 }
        typing = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            for end in Self.query.indices {
                guard !Task.isCancelled else { return }
                self?.field.stringValue = String(Self.query[...end])
                try? await Task.sleep(for: .milliseconds(90))
            }
            await NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                self?.rows.forEach { $0.animator().alphaValue = 1 }
            }
        }
    }

    func stop() {
        typing?.cancel()
        showFinished()
    }

    private func showFinished() {
        field.stringValue = Self.query
        rows.forEach { $0.alphaValue = 1 }
    }
}
