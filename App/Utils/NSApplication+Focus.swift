import AppKit

// MARK: - NSApplication Extension
/// Taking the keyboard for an alert or the onboarding window, and giving it back.
extension NSApplication {
    // MARK: - Methods
    /// `activate()` is only a request, and macOS turns it down while another app is in front. The alert or window would
    /// then be on screen while Return and Esc still go to that app.
    func bringForward() { activate(ignoringOtherApps: true) }

    /// The app has no window left to stay in front for, so the person goes on typing where they were. A menu bar app never
    /// owns the menu bar, so its owner is the app used last, also when that changed in the meantime.
    func giveFocusBack() {
        guard isActive, let previous = NSWorkspace.shared.menuBarOwningApplication, previous != .current else { return }
        yieldActivation(to: previous)
        previous.activate(from: .current)
    }
}
