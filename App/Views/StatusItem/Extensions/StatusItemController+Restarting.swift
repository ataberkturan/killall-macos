import AppKit
import RestartCore

/// Asks, starts a restart in the store and shows how it went. The rules themselves are in `RestartStore`.
extension StatusItemController {
    // MARK: - Methods
    func choose(_ service: Service) {
        if store.rowState(of: service) == .needsHelper { return askForApproval(service) }
        if store.needsConfirmation(service) {
            guard RestartAlerts.confirm(service) else { return }
            store.confirm(service)
        }
        Task {
            icon.showRestarting(String(localized: "Restarting \(service.name)"))
            // No result means the service stopped being ready while the alert was open.
            if let result = await store.restart([service]).first { show(result) } else { showIdleIfFinished() }
        }
    }

    func restartAll(in category: ServiceCategory) {
        let targets = store.restartAllTargets(in: category)
        guard targets.count > 1 else { return targets.forEach(choose) }
        Task {
            icon.showRestarting(String(localized: "Restarting \(targets.count) Services"))
            show(await store.restart(targets), in: category)
        }
    }

    private func askForApproval(_ service: Service) {
        guard RestartAlerts.askForApproval(service),
              let settings = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") else { return }
        NSWorkspace.shared.open(settings)
    }

    private func show(_ result: RestartResult) {
        switch result.outcome {
        case .restarted: showDone(String(localized: "\(result.service.name) Restarted"))
        case .startsWhenNeeded: showDone(String(localized: "\(result.service.name) Starts When Needed"))
        case .failed(let failure):
            showIdleIfFinished()
            RestartAlerts.showFailure(result.service, failure)
        }
    }

    private func show(_ results: [RestartResult], in category: ServiceCategory) {
        let failed = results.filter { $0.failure != nil }
        switch failed.count {
        case 0: showDone(String(localized: "\(results.count) Services Restarted"))
        case 1: failed.forEach(show)
        default:
            showIdleIfFinished()
            RestartAlerts.showFailures(failed.map(\.service), restarted: results.count - failed.count, in: category)
        }
    }

    // With overlapping restarts the icon keeps its restarting state until the last one ends.
    private func showDone(_ text: String) { if store.restarting.isEmpty { icon.showDone(text) } }
    private func showIdleIfFinished() { if store.restarting.isEmpty { icon.showIdle() } }
}
