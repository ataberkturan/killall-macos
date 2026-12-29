import Darwin

/// A process instance. A PID alone is reused by the kernel; a PID with its start time is not.
public struct ProcessIdentity: Hashable, Sendable {
    public let pid: pid_t
    /// Microseconds since 1970.
    public let startTime: UInt64

    public init(pid: pid_t, startTime: UInt64) {
        self.pid = pid
        self.startTime = startTime
    }
}

public struct RunningProcess: Hashable, Sendable {
    public let identity: ProcessIdentity
    /// The executable's full path with every symlink resolved, as the kernel reports it.
    public let path: String
    public let uid: uid_t
    public let parent: pid_t
    /// Exited and not yet collected by its parent. It can't be signalled and counts as stopped.
    public let isZombie: Bool

    public var pid: pid_t { identity.pid }

    public init(identity: ProcessIdentity, path: String, uid: uid_t, parent: pid_t, isZombie: Bool = false) {
        self.identity = identity
        self.path = path
        self.uid = uid
        self.parent = parent
        self.isZombie = isZombie
    }
}

/// Reads the process table. Tests replace it with a scripted table.
public protocol ProcessLookup: Sendable {
    func all() -> [RunningProcess]
    /// Nil when the process is gone.
    func process(pid: pid_t) -> RunningProcess?
}
