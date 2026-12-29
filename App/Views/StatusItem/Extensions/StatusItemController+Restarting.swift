import AppKit
import RestartCore

/// Asks, starts a restart in the store and shows how it went. The rules themselves are in `RestartStore`.
extension StatusItemController {
    // MARK: - Methods
    func choose(_ service: Service) async {
        if store.rowState(of: service) == .needsHelper { return await askForApproval(service) }
        if store.needsConfirmation(service) {
            guard await RestartAlerts.confirm(service) else { return }
            store.confirm(service)
        }
        icon.showRestarting(String(localized: "Restarting \(service.name)"))
        // No result means the service stopped being ready while the alert was open.
        if let result = await store.restart([service]).first { await show(result) } else { showIdleIfFinished() }
    }

    func restartAll(in category: ServiceCategory) async {
        let targets = store.restartAllTargets(in: category)
        guard targets.count > 1 else {
            if let target = targets.first { await choose(target) }
            return
        }
        icon.showRestarting(String(localized: "Restarting \(targets.count) Services"))
        await show(await store.restart(targets), in: category)
    }

    /// Registers the helper and opens System Settings. The person approves it there and chooses the service again.
    private func askForApproval(_ service: Service) async {
        guard store.helper != .unsupportedBuild else { return await RestartAlerts.showUnsupportedBuild(service) }
        guard await RestartAlerts.askForApproval(service) else { return }
        await store.requestHelperApproval()
    }

    private func show(_ result: RestartResult) async {
        switch result.outcome {
        case .restarted: showDone(String(localized: "\(result.service.name) Restarted"))
        case .startsWhenNeeded: showDone(String(localized: "\(result.service.name) Starts When Needed"))
        case .failed(let failure):
            showIdleIfFinished()
            await RestartAlerts.showFailure(result.service, failure)
        }
    }

    private func show(_ results: [RestartResult], in category: ServiceCategory) async {
        let failed = results.filter { $0.failure != nil }
        switch failed.count {
        case 0: showDone(String(localized: "\(results.count) Services Restarted"))
        case 1: await show(failed[0])
        default:
            showIdleIfFinished()
            await RestartAlerts.showFailures(failed.map(\.service), restarted: results.count - failed.count, in: category)
        }
    }

    // With overlapping restarts the icon keeps its restarting state until the last one ends.
    private func showDone(_ text: String) { if store.restarting.isEmpty { icon.showDone(text) } }
    private func showIdleIfFinished() { if store.restarting.isEmpty { icon.showIdle() } }
}
