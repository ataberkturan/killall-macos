/// Opening the app at login.
public protocol LoginItemService: Sendable {
    func status() async -> LoginItemStatus
    func setEnabled(_ isEnabled: Bool) async throws
    /// Opens System Settings where login items are turned on and off.
    func openSettings() async
}
