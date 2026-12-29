import AppKit

/// The menu bar icon and the states it goes through during a restart.
final class StatusIcon {
    // MARK: - Properties
    private let button: NSStatusBarButton?
    private var animation: Task<Void, Never>?
    private let idleImage: NSImage?

    // MARK: - Initialization
    init(button: NSStatusBarButton?) {
        self.button = button
        idleImage = NSImage(resource: .menuBarIcon)
        idleImage?.size = NSSize(width: 18, height: 18)
        idleImage?.isTemplate = true
        showIdle()
    }

    // MARK: - Methods
    func showIdle() {
        animation?.cancel()
        button?.alphaValue = 1
        button?.image = idleImage
        describe(String(localized: "Restart Services"))
    }

    /// Fades between full and half opacity until another state is shown.
    func showRestarting(_ text: String) {
        animation?.cancel()
        button?.image = idleImage
        describe(text)
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            button?.alphaValue = 0.5
            return
        }
        animation = Task { [button] in
            var isFaded = false
            while !Task.isCancelled {
                isFaded.toggle()
                await NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.5
                    button?.animator().alphaValue = isFaded ? 0.5 : 1
                }
            }
        }
    }

    /// Shows a checkmark for a moment, then goes back to idle.
    func showDone(_ text: String) {
        animation?.cancel()
        button?.alphaValue = 1
        let check = NSImage(systemSymbolName: "checkmark.circle", accessibilityDescription: nil)
        check?.isTemplate = true
        button?.image = check
        describe(text)
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        animation = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { self?.showIdle() }
        }
    }

    private func describe(_ text: String) {
        button?.toolTip = text
        button?.setAccessibilityLabel(text)
    }
}
