import RestartCore
import ServiceManagement

/// Open at Login, through the system's own login item for the app. An actor: `SMAppService` talks to another process.
actor SystemLoginItem: LoginItemService {
    // MARK: - Methods
    func isEnabled() -> Bool { SMAppService.mainApp.status == .enabled }

    func setEnabled(_ isEnabled: Bool) async throws {
        if isEnabled {
            try SMAppService.mainApp.register()
        } else {
            try await SMAppService.mainApp.unregister()
        }
    }
}
