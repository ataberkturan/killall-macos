import AppKit
import RestartCore

/// The app's alerts: their words, and showing them one at a time in front of whatever app is in use.
final class RestartAlerts {
    // MARK: - Properties
    /// Called with true before an alert opens and with false once it has closed. The menu stays shut in between.
    var onPresent: (Bool) -> Void = { _ in }

    // MARK: - Methods
    func confirm(_ service: Service) async -> Bool {
        let text = service.interruption ?? String(localized: "This is a background macOS service. Restarting it may interrupt what depends on it.")
        return await run(title: String(localized: "Restart \(service.name)?"), text: text,
                   buttons: [String(localized: "Restart"), String(localized: "Cancel")]) == .alertFirstButtonReturn
    }

    /// Returns true when the person wants to open System Settings.
    func askForApproval(_ service: Service) async -> Bool {
        await run(title: String(localized: "Allow Restarting System Services?"),
            text: String(localized: "\(service.name) is a system service. Approve \(appName) once in System Settings and system services restart without a password."),
            buttons: [String(localized: "Open System Settings"), String(localized: "Not Now")]) == .alertFirstButtonReturn
    }

    func showFailure(_ service: Service, _ failure: RestartFailure) async {
        let reason = switch failure {
        case .permissionDenied: String(localized: "macOS didn’t allow this service to be restarted.")
        case .didNotStop: String(localized: "The service is still running and didn’t respond to the request.")
        case .didNotReturn: String(localized: "The service stopped but hasn’t started again. macOS may start it when it’s needed.")
        case .helperUnavailable: String(localized: "The part of \(appName) that restarts system services didn’t respond. The service is still running.")
        }
        await run(title: String(localized: "\(service.name) Couldn’t Be Restarted"), text: reason, buttons: [String(localized: "OK")])
    }

    func showFailures(_ failed: [Service], restarted: Int, in category: ServiceCategory) async {
        var text = failed.map(\.name).joined(separator: "\n")
        let name = category.style.fullName
        if restarted == 1 { text += "\n\n" + String(localized: "The other service in \(name) restarted.") }
        if restarted > 1 { text += "\n\n" + String(localized: "The other \(restarted) services in \(name) restarted.") }
        await run(title: String(localized: "\(failed.count) Services Couldn’t Be Restarted"), text: text, buttons: [String(localized: "OK")])
    }

    /// This copy of the app can't use the helper at all. Nothing in System Settings would change that.
    func showUnsupportedBuild(_ service: Service) async {
        await run(title: String(localized: "\(service.name) Can’t Be Restarted by This Copy"),
            text: String(localized: "\(service.name) is a system service. Restarting it needs a copy of \(appName) that is signed by its developer."),
            buttons: [String(localized: "OK")])
    }

    func showLoginItemFailure(_ error: any Error) async {
        await run(title: String(localized: "Open at Login Couldn’t Be Changed"), text: error.localizedDescription, buttons: [String(localized: "OK")])
    }

    /// Runs the alert from the run loop, not from the calling task. A modal alert inside a main-actor task holds up
    /// every other one, and with it a Restart All that is still going on.
    ///
    /// The default mode doesn't run while a menu or another alert is open, so an alert waits for either to close.
    @discardableResult
    private func run(title: String, text: String, buttons: [String]) async -> NSApplication.ModalResponse {
        await withCheckedContinuation { continuation in
            RunLoop.main.perform(inModes: [.default]) {
                MainActor.assumeIsolated { continuation.resume(returning: self.present(title: title, text: text, buttons: buttons)) }
            }
        }
    }

    private func present(title: String, text: String, buttons: [String]) -> NSApplication.ModalResponse {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        buttons.forEach { alert.addButton(withTitle: $0) }
        let escape = closeOnEscape(alert)
        let wasActive = NSApp.isActive
        onPresent(true)
        // Runs once the alert is on screen. Before that macOS doesn't let the app come forward.
        RunLoop.main.perform(inModes: [.modalPanel]) { MainActor.assumeIsolated { self.bringForward() } }
        let response = alert.runModal()
        onPresent(false)
        if !wasActive { giveFocusBack() }
        escape.map(NSEvent.removeMonitor)
        return response
    }

    /// `activate()` is only a request, and macOS turns it down while another app is in front. The alert would then
    /// be on screen while Return and Esc still go to that app.
    func bringForward() { NSApp.activate(ignoringOtherApps: true) }

    /// The app has no window to stay in front for, so the person goes on typing where they were. A menu bar app never
    /// owns the menu bar, so its owner is the app used last, also when that changed while the alert was open.
    private func giveFocusBack() {
        guard NSApp.isActive, let previous = NSWorkspace.shared.menuBarOwningApplication, previous != .current else { return }
        NSApp.yieldActivation(to: previous)
        previous.activate(from: .current)
    }

    /// Esc presses the last button, which never does anything but close the alert. AppKit gives Esc only to a button
    /// titled "Cancel", and a lone OK already uses its one key equivalent for Return.
    private func closeOnEscape(_ alert: NSAlert) -> Any? {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.charactersIgnoringModifiers == "\u{1b}", event.window === alert.window else { return event }
            alert.buttons.last?.performClick(nil)
            return nil
        }
    }
}
