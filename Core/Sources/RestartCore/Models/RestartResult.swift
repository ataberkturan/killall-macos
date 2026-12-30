public struct RestartResult: Equatable, Sendable {
    // MARK: - Properties
    public let service: Service
    public let outcome: RestartOutcome

    /// Nil when the restart succeeded.
    public var failure: RestartFailure? {
        if case .failed(let failure) = outcome { failure } else { nil }
    }

    /// What the person has to do now, when the service stopped and stays away until then.
    public var startHint: String? { outcome == .startsWhenNeeded ? service.startHint : nil }
}
