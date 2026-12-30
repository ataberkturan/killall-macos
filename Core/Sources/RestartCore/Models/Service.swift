import ServiceControl

public struct Service: Codable, Hashable, Identifiable, Sendable {
    // MARK: - Properties
    /// The process name, for example "coreaudiod".
    public let id: String
    public let name: String
    public let summary: String
    /// What people might type when this service misbehaves.
    public let problems: [String]
    /// Nil for a running macOS service that is not in the catalog.
    public let category: ServiceCategory?
    public let risk: RiskLevel
    /// What a restart interrupts. Present exactly when `risk` is `.disruptive`.
    public let interruption: String?
    /// What starts it again when it stays stopped. Only for a service that is known to wait for a person.
    public let startHint: String?
    /// The launchd jobs that run this process. A restart stops every running one.
    public let jobs: [LaunchdJob]

    /// True for the few processes whose restart would close the login session. They are always locked.
    public var endsSession: Bool { LockedServices.reason(forProcessNamed: id) == .endsSession }

    // MARK: - Methods
    /// A service found on this Mac that the catalog doesn't describe. It is known only by its process name.
    public static func other(id: String, risk: RiskLevel, jobs: [LaunchdJob] = []) -> Service {
        Service(id: id, name: id, summary: "", problems: [], category: nil, risk: risk, interruption: nil, startHint: nil, jobs: jobs)
    }
}
