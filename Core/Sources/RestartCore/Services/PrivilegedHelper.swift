import ServiceControl

/// The root helper, as the app sees it. The real one registers a launch daemon and talks to it over XPC.
public protocol PrivilegedHelper: Sendable {
    func status() async -> HelperStatus
    func requestApproval() async
    /// Asks the helper to stop a system job. Nil when the helper couldn't be reached or didn't answer in time.
    func stop(label: String) async -> HelperReply?
}
