/// How far asking for the helper's approval is.
public enum ApprovalRequest: Equatable, Sendable {
    case notAsked, waiting
    /// The helper couldn't be registered, so System Settings has nothing to turn on.
    case failed
}
