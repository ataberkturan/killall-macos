import AppKit
import RestartCore

/// The words and pictures of every page.
extension OnboardingPageView.Content {
    // MARK: - Methods
    static func purpose() -> Self {
        .init(picture: appIcon(), title: String(localized: "Welcome to \(appName)"),
              subtitle: String(localized: "Restart what’s stuck, not your Mac."),
              rows: [
                OnboardingRow(symbol: "speaker.slash", title: String(localized: "When Something Stops Working"),
                              text: String(localized: "Sound, Bluetooth and notifications run on macOS services that can get stuck.")),
                OnboardingRow(symbol: "arrow.clockwise", title: String(localized: "Restart Just That Service"),
                              text: String(localized: "It’s quick, and it often helps.")),
                OnboardingRow(symbol: "macwindow.on.rectangle", title: String(localized: "Keep Your Apps Open"),
                              text: String(localized: "No need to quit your other apps or log out.")),
              ],
              primary: String(localized: "Continue"))
    }

    static func usage(picture: NSView) -> Self {
        .init(picture: picture, title: String(localized: "Describe the Problem"),
              subtitle: String(localized: "Click \(appName) in the menu bar, type what’s wrong and choose a service to restart it."),
              primary: String(localized: "Continue"), secondary: String(localized: "Back"))
    }

    static func approval(_ request: ApprovalRequest) -> Self {
        .init(picture: systemServices(), title: String(localized: "Allow System Services"),
              subtitle: String(localized: "To restart services like Audio, Bluetooth and Wi-Fi, \(appName) needs an administrator’s approval once."),
              rows: [
                OnboardingRow(symbol: "1.circle.fill", title: String(localized: "Open System Settings")),
                OnboardingRow(symbol: "2.circle.fill", title: String(localized: "Turn on \(appName)")),
                OnboardingRow(symbol: "3.circle.fill", title: String(localized: "Confirm if macOS asks for a password")),
              ],
              status: Status(request),
              primary: String(localized: "Open System Settings"), secondary: String(localized: "Not Now"))
    }

    static func ready(helper: HelperStatus, entry: OnboardingEntry, checkbox: NSButton) -> Self {
        let status: Status? = switch helper {
        case .enabled: .done(String(localized: "System services are allowed"))
        case .unsupportedBuild: .note(String(localized: "This copy can’t restart system services."))
        case .requiresApproval, .notRegistered: nil
        }
        return .init(picture: appIcon(), title: String(localized: "\(appName) Is Ready"),
              subtitle: entry == .serviceChosen ? String(localized: "Choose the service again to restart it.")
                                                       : String(localized: "Find it in the menu bar when something gets stuck."),
              status: status, checkbox: checkbox,
              primary: String(localized: "Done"))
    }

    // MARK: - Pictures
    private static func appIcon() -> NSView {
        let view = NSImageView()
        view.image = NSApp.applicationIconImage
        view.imageScaling = .scaleProportionallyUpOrDown
        view.setAccessibilityElement(false)
        view.widthAnchor.constraint(equalToConstant: 96).isActive = true
        view.heightAnchor.constraint(equalToConstant: 96).isActive = true
        return view
    }

    private static func systemServices() -> NSView {
        let icons = [ServiceCategory.audio, .bluetooth, .network].map { category in
            let icon = IconView(symbol: category.style.symbol, color: category.style.color, size: 52)
            icon.widthAnchor.constraint(equalToConstant: 52).isActive = true
            icon.heightAnchor.constraint(equalToConstant: 52).isActive = true
            return icon
        }
        let stack = NSStackView(views: icons)
        stack.spacing = 12
        stack.setAccessibilityHidden(true)
        return stack
    }
}

// MARK: - OnboardingPageView.Content.Status Extension
extension OnboardingPageView.Content.Status {
    // MARK: - Initialization
    init(_ request: ApprovalRequest) {
        self = switch request {
        case .notAsked: .note(String(localized: "Dock, Finder and Notification Center work without it."))
        case .waiting: .waiting(String(localized: "Waiting for approval…"))
        case .failed: .note(String(localized: "Couldn’t add \(appName). Move it to Applications and try again."))
        }
    }
}
