/// What is remembered between launches. macOS quits the app when its switch in System Settings is turned off, so the
/// approval has to survive a relaunch.
public enum OnboardingProgress: String, Sendable {
    case notStarted, awaitingApproval, finished

    // MARK: - Initialization
    public init(stored: String?) { self = stored.flatMap(Self.init) ?? .notStarted }
}
