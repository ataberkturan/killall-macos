import RestartCore
import ServiceManagement

/// Open at Login, through the system's own login item for the app. An actor: `SMAppService` talks to another process.
actor SystemLoginItem: LoginItemService {
    // MARK: - Methods
    func status() -> LoginItemStatus {
        switch SMAppService.mainApp.status {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        case .notRegistered, .notFound: .disabled
        @unknown default: .disabled
        }
    }

    func openSettings() { SMAppService.openSystemSettingsLoginItems() }

    func setEnabled(_ isEnabled: Bool) async throws {
        if isEnabled {
            try SMAppService.mainApp.register()
        } else {
            try await SMAppService.mainApp.unregister()
        }
    }
}
