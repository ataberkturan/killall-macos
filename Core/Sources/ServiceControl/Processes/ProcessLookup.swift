import Darwin

/// Reads the process table. Tests replace it with a scripted table.
public protocol ProcessLookup: Sendable {
    func all() -> [RunningProcess]
    /// Nil when the process is gone.
    func process(pid: pid_t) -> RunningProcess?
}

// MARK: - ProcessLookup Extension
extension ProcessLookup {
    /// Whether this very instance is still running. A zombie has exited, and a reused PID has another start time.
    public func isRunning(_ instance: RunningProcess) -> Bool {
        guard let current = process(pid: instance.pid) else { return false }
        return current.identity == instance.identity && !current.isZombie
    }
}
