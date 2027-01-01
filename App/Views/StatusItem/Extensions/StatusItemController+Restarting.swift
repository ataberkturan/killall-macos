import AppKit
import RestartCore

/// Asks, starts a restart in the store and shows how it went. The rules themselves are in `RestartStore`.
extension StatusItemController {
    // MARK: - Methods
    func choose(_ service: Service) async {
        if store.rowState(of: service) == .needsHelper { return await askForApproval(service) }
        if store.needsConfirmation(service) {
            guard await alerts.confirm(service) else { return }
            store.confirm(service)
        }
        icon.showRestarting(String(localized: "Restarting \(service.name)"))
        // No result means the service stopped being ready while the alert was open.
        guard let result = await store.restart([service]).first else { return showIdleIfFinished() }
        await show(result)
    }

    func restartAll(in category: ServiceCategory) async {
        let targets = store.restartAllTargets(in: category)
        guard targets.count > 1 else {
            if let target = targets.first { await choose(target) }
            return
        }
        icon.showRestarting(String(localized: "Restarting \(targets.count) Services"))
        let results = await store.restart(targets)
        guard !results.isEmpty else { return showIdleIfFinished() }
        await show(results, in: category)
    }

    /// The onboarding window asks. The person chooses the service again afterwards.
    private func askForApproval(_ service: Service) async {
        if !onApprovalNeeded() { await alerts.showUnsupportedBuild(service) }
    }

    private func show(_ result: RestartResult) async {
        switch result.outcome {
        case .restarted: showDone(String(localized: "\(result.service.name) Restarted"))
        case .startsWhenNeeded:
            showDone(String(localized: "\(result.service.name) Starts When Needed"))
            await showStartHints(for: [result])
        case .failed(let failure):
            showIdleIfFinished()
            await alerts.showFailure(result.service, failure)
        }
    }

    private func show(_ results: [RestartResult], in category: ServiceCategory) async {
        let failed = results.filter { $0.failure != nil }
        switch failed.count {
        case 0: showDone(String(localized: "\(results.count) Services Restarted"))
        case 1: await show(failed[0])
        default:
            showIdleIfFinished()
            await alerts.showFailures(failed.map(\.service), restarted: results.count - failed.count, in: category)
        }
        await showStartHints(for: results)
    }

    private func showStartHints(for results: [RestartResult]) async {
        for result in results {
            if let hint = result.startHint { await alerts.showStartHint(result.service, hint) }
        }
    }

    // With overlapping restarts the icon keeps its restarting state until the last one ends.
    func showDone(_ text: String) { if store.restarting.isEmpty { icon.showDone(text) } }
    private func showIdleIfFinished() { if store.restarting.isEmpty { icon.showIdle() } }
}
