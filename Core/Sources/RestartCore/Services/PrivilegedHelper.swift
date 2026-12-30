import ServiceControl

/// The root helper, as the app sees it. The real one registers a launch daemon and talks to it over XPC.
public protocol PrivilegedHelper: Sendable {
    func status() async -> HelperStatus
    /// Registers the launch daemon. Says nothing when that fails, which is normal while the approval is missing:
    /// `status()` has the answer.
    func register() async
    /// Registers the launch daemon anew, so that macOS decides again whether it is allowed. Without the approval that
    /// changes nothing.
    func renewRegistration() async
    /// Opens System Settings where an administrator allows the helper.
    func openSettings() async
    /// Asks the helper to stop a system job. Nil when the helper couldn't be reached or didn't answer in time.
    func stop(label: String) async -> HelperReply?
}
