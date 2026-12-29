import AppKit

/// A window with nothing but a close button, like the welcome windows of Apple's own apps.
///
/// The app has no main menu, so nothing else would answer ⌘W, and Esc closes only panels.
final class OnboardingWindow: NSWindow {
    // MARK: - Properties
    private var isIgnoringRepeatedInput = false

    // MARK: - Initialization
    init() {
        super.init(contentRect: NSRect(origin: .zero, size: OnboardingPageView.size),
                   styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        // For VoiceOver and Mission Control.
        title = String(localized: "Welcome to \(appName)")
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
    }

    // MARK: - Methods
    override func cancelOperation(_ sender: Any?) { performClose(sender) }

    /// Every page has its main button in the same place. Without this, a double click or a held Return would run through
    /// the pages and press Open System Settings before anyone has read why.
    func ignoreRepeatedInput() { isIgnoringRepeatedInput = true }

    override func sendEvent(_ event: NSEvent) {
        if !isRepeated(event) { super.sendEvent(event) }
    }

    private func isRepeated(_ event: NSEvent) -> Bool {
        switch event.type {
        case .leftMouseDown where event.clickCount <= 1, .keyDown where !event.isARepeat: isIgnoringRepeatedInput = false
        case .leftMouseDown, .leftMouseUp, .keyDown: return isIgnoringRepeatedInput
        default: break
        }
        return false
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if isRepeated(event) { return true }
        // Caps Lock doesn't count as a modifier here.
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
        if modifiers == .command, event.charactersIgnoringModifiers?.lowercased() == "w" {
            performClose(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}
