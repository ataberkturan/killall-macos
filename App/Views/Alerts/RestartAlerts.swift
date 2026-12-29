import AppKit
import RestartCore

/// The app's four alerts. The system draws them; only the words are ours.
enum RestartAlerts {
    // MARK: - Methods
    static func confirm(_ service: Service) -> Bool {
        let text = service.interruption ?? String(localized: "This is a background macOS service. Restarting it may interrupt what depends on it.")
        return run(title: String(localized: "Restart \(service.name)?"), text: text,
                   buttons: [String(localized: "Restart"), String(localized: "Cancel")]) == .alertFirstButtonReturn
    }

    /// Returns true when the person wants to open System Settings.
    static func askForApproval(_ service: Service) -> Bool {
        run(title: String(localized: "Allow Restarting System Services?"),
            text: String(localized: "\(service.name) is a system service. Approve \(appName) once in System Settings and system services restart without a password."),
            buttons: [String(localized: "Open System Settings"), String(localized: "Not Now")]) == .alertFirstButtonReturn
    }

    static func showFailure(_ service: Service, _ failure: RestartFailure) {
        let reason = switch failure {
        case .permissionDenied: String(localized: "macOS didn’t allow this service to be restarted.")
        case .didNotStop: String(localized: "The service is still running and didn’t respond to the request.")
        case .didNotReturn: String(localized: "The service stopped but hasn’t started again. macOS may start it when it’s needed.")
        }
        run(title: String(localized: "\(service.name) Couldn’t Be Restarted"), text: reason, buttons: [String(localized: "OK")])
    }

    static func showFailures(_ failed: [Service], restarted: Int, in category: ServiceCategory) {
        var text = failed.map(\.name).joined(separator: "\n")
        let name = category.style.fullName
        if restarted == 1 { text += "\n\n" + String(localized: "The other service in \(name) restarted.") }
        if restarted > 1 { text += "\n\n" + String(localized: "The other \(restarted) services in \(name) restarted.") }
        run(title: String(localized: "\(failed.count) Services Couldn’t Be Restarted"), text: text, buttons: [String(localized: "OK")])
    }

    @discardableResult
    private static func run(title: String, text: String, buttons: [String]) -> NSApplication.ModalResponse {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        buttons.forEach { alert.addButton(withTitle: $0) }
        NSApp.activate()
        return alert.runModal()
    }
}
