/// Whether the helper that restarts system services may run.
public enum HelperStatus: Equatable, Sendable {
    case enabled
    /// Registered, and waiting for an administrator to allow it in System Settings.
    case requiresApproval
    case notRegistered
    /// This copy of the app isn't signed by its developer, so the helper would refuse it. Nothing is registered.
    case unsupportedBuild
}
