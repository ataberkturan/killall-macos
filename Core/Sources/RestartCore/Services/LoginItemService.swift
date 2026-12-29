/// Opening the app at login.
public protocol LoginItemService: Sendable {
    func isEnabled() async -> Bool
    func setEnabled(_ isEnabled: Bool) async throws
}
