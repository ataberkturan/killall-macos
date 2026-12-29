/// What really happened to a service, checked after the attempt.
public enum RestartOutcome: Equatable, Sendable {
    case restarted
    /// It stopped, and macOS launches it again on demand. A success.
    case startsWhenNeeded
    case failed(RestartFailure)
}

public enum RestartFailure: Error, Equatable, Sendable {
    case permissionDenied, didNotStop, didNotReturn
    /// The helper that stops system services didn't answer, and the service is still running.
    case helperUnavailable
}
