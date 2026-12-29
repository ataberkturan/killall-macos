/// Whether the app opens at login.
public enum LoginItemStatus: Equatable, Sendable {
    case enabled, disabled
    /// Turned off in System Settings. Only the person can turn it on again, there.
    case requiresApproval
}

public enum LoginItemError: Error, Equatable { case requiresApproval }
