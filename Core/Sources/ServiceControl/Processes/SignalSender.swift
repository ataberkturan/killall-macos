import Darwin

/// The only place the app and the helper send a signal from. Tests replace it with a recorder.
public protocol SignalSender: Sendable {
    /// Returns 0, or the `errno` of the failure.
    func send(_ signal: Int32, to pid: pid_t) -> Int32
}

public struct SystemSignalSender: SignalSender {
    // MARK: - Initialization
    public init() {}

    // MARK: - Methods
    /// Only `SIGTERM` and `SIGKILL`, and never to a process group (0 or negative), launchd or ourselves.
    static func isPermitted(_ signal: Int32, to pid: pid_t, own: pid_t) -> Bool {
        pid > 1 && pid != own && (signal == SIGTERM || signal == SIGKILL)
    }

    public func send(_ signal: Int32, to pid: pid_t) -> Int32 {
        guard Self.isPermitted(signal, to: pid, own: getpid()) else { return EINVAL }
        return kill(pid, signal) == 0 ? 0 : errno
    }
}
