import Darwin

/// Which processes belong to a job: the ones launchd started from the job's executable, for the right owner.
public struct ServiceTarget: Hashable, Sendable {
    // MARK: - Properties
    public enum Owner: Hashable, Sendable {
        /// The agent's copy that belongs to this user. Other people's copies are never touched.
        case user(uid_t)
        /// A daemon. Daemons run as root or as a system account such as `_coreaudiod`, all below 500.
        case system
    }

    public let path: String
    public let owner: Owner

    // MARK: - Initialization
    public init(path: String, owner: Owner) {
        self.path = path
        self.owner = owner
    }

    public init(_ definition: JobDefinition, user: uid_t) {
        self.init(path: definition.program, owner: definition.job.domain == .user ? .user(user) : .system)
    }

    // MARK: - Methods
    /// The full path keeps iOS Simulator copies out, and so does the parent: launchd is PID 1, the Simulator's
    /// `launchd_sim` is not.
    public func matches(_ process: RunningProcess) -> Bool {
        guard process.path == path, process.parent == 1, process.pid > 1, !process.isZombie else { return false }
        return switch owner {
        case .user(let uid): process.uid == uid
        case .system: process.uid < 500
        }
    }
}
