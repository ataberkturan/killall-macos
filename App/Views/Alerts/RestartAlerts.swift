import AppKit
import RestartCore

/// The app's alerts. The system draws them; only the words are ours.
enum RestartAlerts {
    // MARK: - Methods
    static func confirm(_ service: Service) async -> Bool {
        let text = service.interruption ?? String(localized: "This is a background macOS service. Restarting it may interrupt what depends on it.")
        return await run(title: String(localized: "Restart \(service.name)?"), text: text,
                   buttons: [String(localized: "Restart"), String(localized: "Cancel")]) == .alertFirstButtonReturn
    }

    /// Returns true when the person wants to open System Settings.
    static func askForApproval(_ service: Service) async -> Bool {
        await run(title: String(localized: "Allow Restarting System Services?"),
            text: String(localized: "\(service.name) is a system service. Approve \(appName) once in System Settings and system services restart without a password."),
            buttons: [String(localized: "Open System Settings"), String(localized: "Not Now")]) == .alertFirstButtonReturn
    }

    static func showFailure(_ service: Service, _ failure: RestartFailure) async {
        let reason = switch failure {
        case .permissionDenied: String(localized: "macOS didn’t allow this service to be restarted.")
        case .didNotStop: String(localized: "The service is still running and didn’t respond to the request.")
        case .didNotReturn: String(localized: "The service stopped but hasn’t started again. macOS may start it when it’s needed.")
        case .helperUnavailable: String(localized: "The part of \(appName) that restarts system services didn’t respond. The service is still running.")
        }
        await run(title: String(localized: "\(service.name) Couldn’t Be Restarted"), text: reason, buttons: [String(localized: "OK")])
    }

    static func showFailures(_ failed: [Service], restarted: Int, in category: ServiceCategory) async {
        var text = failed.map(\.name).joined(separator: "\n")
        let name = category.style.fullName
        if restarted == 1 { text += "\n\n" + String(localized: "The other service in \(name) restarted.") }
        if restarted > 1 { text += "\n\n" + String(localized: "The other \(restarted) services in \(name) restarted.") }
        await run(title: String(localized: "\(failed.count) Services Couldn’t Be Restarted"), text: text, buttons: [String(localized: "OK")])
    }

    /// This copy of the app can't use the helper at all. Nothing in System Settings would change that.
    static func showUnsupportedBuild(_ service: Service) async {
        await run(title: String(localized: "\(service.name) Can’t Be Restarted by This Copy"),
            text: String(localized: "\(service.name) is a system service. Restarting it needs a copy of \(appName) that is signed by its developer."),
            buttons: [String(localized: "OK")])
    }

    static func showLoginItemFailure(_ error: any Error) async {
        await run(title: String(localized: "Open at Login Couldn’t Be Changed"), text: error.localizedDescription, buttons: [String(localized: "OK")])
    }

    /// Runs the alert from the run loop, not from the calling task. A modal alert inside a main-actor task holds up
    /// every other one, and with it a Restart All that is still going on.
    @discardableResult
    private static func run(title: String, text: String, buttons: [String]) async -> NSApplication.ModalResponse {
        await withCheckedContinuation { continuation in
            RunLoop.main.perform(inModes: [.common]) {
                MainActor.assumeIsolated {
                    let alert = NSAlert()
                    alert.messageText = title
                    alert.informativeText = text
                    buttons.forEach { alert.addButton(withTitle: $0) }
                    NSApp.activate()
                    continuation.resume(returning: alert.runModal())
                }
            }
        }
    }
}
