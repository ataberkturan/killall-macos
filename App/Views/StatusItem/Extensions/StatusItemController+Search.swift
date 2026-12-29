import AppKit
import RestartCore

/// Shows results while the person types.
extension StatusItemController: NSSearchFieldDelegate {
    // MARK: - Methods
    func controlTextDidChange(_ notification: Notification) {
        menuState.setQuery(searchRow.field.stringValue)
        showContent()
        announceResults()
    }

    /// Says how many results there are once the person stops typing, so it doesn't talk over every key.
    private func announceResults() {
        searchAnnouncement?.cancel()
        guard case .results = menuState.screen else { return }
        searchAnnouncement = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.6))
            guard !Task.isCancelled, let self else { return }
            let summary = switch menuState.choices.count {
            case 0: String(localized: "No Results")
            case 1: String(localized: "1 result")
            case let count: String(localized: "\(count) results")
            }
            content.announceSelection(after: summary)
        }
    }
}
