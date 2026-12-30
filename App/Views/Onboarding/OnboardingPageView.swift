import AppKit

/// One page of the onboarding, laid out like the welcome windows of Apple's own apps: a picture, a large title,
/// one sentence, a few rows, and one main button at the bottom.
///
/// Every page has the same size, so the window doesn't jump and the main button stays under the pointer.
final class OnboardingPageView: NSView {
    // MARK: - Properties
    static let size = NSSize(width: 520, height: 580)
    private static let margin: CGFloat = 56

    struct Content {
        enum Status {
            case done(String), waiting(String), note(String)

            var text: String {
                switch self {
                case .done(let text), .waiting(let text), .note(let text): text
                }
            }
        }

        var picture: NSView
        var title: String
        var subtitle: String
        var rows: [OnboardingRow] = []
        var status: Status?
        var checkbox: NSButton?
        var primary: String
        var secondary: String?
    }

    let title: NSTextField
    let primaryButton: NSButton
    private let footer = NSStackView()
    private var statusView: NSView?
    private let onPrimary: () -> Void
    private let onSecondary: () -> Void

    // MARK: - Initialization
    init(_ content: Content, onPrimary: @escaping () -> Void, onSecondary: @escaping () -> Void = {}) {
        self.onPrimary = onPrimary
        self.onSecondary = onSecondary
        title = NSTextField(wrappingLabelWithString: content.title)
        primaryButton = NSButton(title: content.primary, target: nil, action: #selector(pressPrimary))
        super.init(frame: NSRect(origin: .zero, size: Self.size))

        title.font = .systemFont(ofSize: 30, weight: .bold)
        title.alignment = .center
        title.isSelectable = false
        let subtitle = NSTextField(wrappingLabelWithString: content.subtitle)
        subtitle.font = .preferredFont(forTextStyle: .title3)
        subtitle.textColor = .menuSecondaryText
        subtitle.alignment = .center
        subtitle.isSelectable = false

        let header = NSStackView(views: [content.picture, title, subtitle])
        header.orientation = .vertical
        header.spacing = 8
        header.setCustomSpacing(20, after: content.picture)

        let body = NSStackView(views: content.rows)
        body.orientation = .vertical
        body.alignment = .leading
        body.spacing = 18

        footer.orientation = .vertical
        footer.spacing = 14
        content.status.map(show)
        content.checkbox.map(footer.addArrangedSubview)

        primaryButton.target = self
        primaryButton.keyEquivalent = "\r"
        let secondaryButton = NSButton(title: content.secondary ?? String(localized: "Back"), target: self, action: #selector(pressSecondary))
        if #available(macOS 26, *) {
            primaryButton.tintProminence = .primary
            for button in [primaryButton, secondaryButton] {
                button.bezelStyle = .glass
                button.borderShape = .capsule
                button.controlSize = .extraLarge
            }
        } else {
            // Standard push buttons. The key equivalent already gives the main one the accent color.
            for button in [primaryButton, secondaryButton] { button.controlSize = .large }
        }
        // Keeps its place when a page has no second button, so the main one is always in the same spot.
        secondaryButton.isHidden = content.secondary == nil

        for view in [header, body, footer, primaryButton, secondaryButton] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.size.width),
            heightAnchor.constraint(equalToConstant: Self.size.height),
            header.topAnchor.constraint(equalTo: topAnchor, constant: content.rows.isEmpty ? 84 : 52),
            header.centerXAnchor.constraint(equalTo: centerXAnchor),
            header.widthAnchor.constraint(equalTo: widthAnchor, constant: -2 * Self.margin),
            body.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 32),
            body.centerXAnchor.constraint(equalTo: centerXAnchor),
            body.widthAnchor.constraint(lessThanOrEqualTo: header.widthAnchor),
            footer.centerXAnchor.constraint(equalTo: centerXAnchor),
            footer.widthAnchor.constraint(lessThanOrEqualTo: header.widthAnchor),
            footer.bottomAnchor.constraint(equalTo: primaryButton.topAnchor, constant: -20),
            footer.topAnchor.constraint(greaterThanOrEqualTo: body.bottomAnchor, constant: 12),
            primaryButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            primaryButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 240),
            secondaryButton.widthAnchor.constraint(equalTo: primaryButton.widthAnchor),
            secondaryButton.topAnchor.constraint(equalTo: primaryButton.bottomAnchor, constant: 10),
            secondaryButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            secondaryButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -20),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: - Methods
    func show(_ status: Content.Status) {
        statusView?.removeFromSuperview()
        let view = Self.makeStatusView(status)
        footer.insertArrangedSubview(view, at: 0)
        statusView = view
        // The old one was part of the Tab order, which ends where it was taken out.
        window?.recalculateKeyViewLoop()
    }

    @objc private func pressPrimary() { onPrimary() }
    @objc private func pressSecondary() { onSecondary() }

    private static func makeStatusView(_ status: Content.Status) -> NSView {
        let mark: NSView?
        switch status {
        case .note:
            mark = nil
        case .done:
            let check = NSImageView.decoration(NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil))
            check.contentTintColor = .systemGreen
            mark = check
        case .waiting:
            let spinner = NSProgressIndicator()
            spinner.style = .spinning
            spinner.controlSize = .small
            spinner.startAnimation(nil)
            // The text beside it says the same.
            spinner.setAccessibilityElement(false)
            mark = spinner
        }
        let label = NSTextField(wrappingLabelWithString: status.text)
        label.font = .preferredFont(forTextStyle: .body)
        label.textColor = .menuSecondaryText
        label.alignment = .center
        label.isSelectable = false
        let stack = NSStackView(views: [mark, label].compactMap(\.self))
        stack.spacing = 6
        return stack
    }
}
