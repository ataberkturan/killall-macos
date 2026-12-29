import Foundation

/// The helper's whole decision: is this label something it may stop, and if so, stop it.
///
/// It lives here, not in the helper target, so that it is unit tested with fakes.
public actor HelperRequestHandler {
    // MARK: - Properties
    static let maximumRequestsInFlight = 4

    private let stopper: ServiceStopper
    /// The labels it agrees to look up at all. Everything else Apple ships is refused, whatever it is.
    private let allowed: Set<String>
    private let makeIndex: @Sendable () -> LaunchdJobIndex
    private var index: LaunchdJobIndex?
    /// Programs, not labels: two labels with one executable name the same processes.
    private var inFlight: Set<String> = []

    public var isIdle: Bool { inFlight.isEmpty }

    // MARK: - Initialization
    public init(stopper: ServiceStopper, allowed: Set<String> = AllowedSystemJobs.labels,
                index: @escaping @Sendable () -> LaunchdJobIndex = { LaunchdJobIndex(domains: [.system]) }) {
        self.stopper = stopper
        self.allowed = allowed
        makeIndex = index
    }

    // MARK: - Methods
    public func stop(label: String) async -> HelperReply {
        guard LaunchdJobIndex.isValidLabel(label) else { return .invalidRequest }
        guard allowed.contains(label) else { return .notAllowed }
        // Read once: the directories can't change while the system is running.
        let index = index ?? makeIndex()
        self.index = index
        guard let definition = index.definition(for: LaunchdJob(label: label, domain: .system)) else { return .unknownService }
        guard LockedServices.reason(forProcessNamed: definition.processName) == nil else { return .locked }
        guard !inFlight.contains(definition.program), inFlight.count < Self.maximumRequestsInFlight else { return .busy }

        inFlight.insert(definition.program)
        defer { inFlight.remove(definition.program) }
        return switch await stopper.stop(ServiceTarget(path: definition.program, owner: .system)) {
        case .stopped: .stopped
        case .notRunning: .notRunning
        case .denied: .denied
        case .didNotStop: .didNotStop
        }
    }
}
