public struct RestartResult: Equatable, Sendable {
    // MARK: - Properties
    public let service: Service
    public let outcome: RestartOutcome

    /// Nil when the restart succeeded.
    public var failure: RestartFailure? {
        if case .failed(let failure) = outcome { failure } else { nil }
    }
}
