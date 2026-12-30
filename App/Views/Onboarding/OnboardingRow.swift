import AppKit

/// A symbol with a short heading, and sometimes one sentence below it.
final class OnboardingRow: NSStackView {
    // MARK: - Initialization
    /// One step of several. The number is white in every appearance; a plain filled symbol would show the window through it.
    convenience init(step: Int, title: String) {
        self.init(symbol: "\(step).circle.fill", colors: [.white, .controlAccentColor], title: title)
    }

    init(symbol: String, colors: [NSColor] = [.controlAccentColor], title: String, text: String? = nil) {
        super.init(frame: .zero)
        let image = NSImageView.decoration(NSImage(systemSymbolName: symbol, accessibilityDescription: nil))
        image.symbolConfiguration = .init(pointSize: 26, weight: .regular).applying(.init(paletteColors: colors))
        image.widthAnchor.constraint(equalToConstant: 40).isActive = true

        let heading = NSTextField(wrappingLabelWithString: title)
        heading.font = .preferredFont(forTextStyle: .headline)
        let labels = NSStackView(views: [heading])
        labels.orientation = .vertical
        labels.alignment = .leading
        labels.spacing = 2
        if let text {
            let detail = NSTextField(wrappingLabelWithString: text)
            detail.font = .preferredFont(forTextStyle: .body)
            detail.textColor = .menuSecondaryText
            detail.isSelectable = false
            detail.preferredMaxLayoutWidth = 320
            labels.addArrangedSubview(detail)
        }
        heading.isSelectable = false
        heading.preferredMaxLayoutWidth = 320

        orientation = .horizontal
        alignment = .centerY
        spacing = 14
        [image, labels].forEach(addArrangedSubview)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}
