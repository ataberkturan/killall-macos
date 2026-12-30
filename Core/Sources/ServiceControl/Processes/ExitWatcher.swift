import Darwin
import Synchronization

/// Tells how a process ended. Tests replace it with a scripted one.
public protocol ExitWatcher: Sendable {
    /// Watches from now on, so call it before the signal. The result gives the status as `wait` reports it: 0 for a
    /// clean exit. Nil while the process runs, and always nil for one the kernel tells nothing about.
    func watch(pid: pid_t) -> @Sendable () -> Int32?
}

/// Asks the kernel through kqueue. It answers for every process this user may signal, not only for children, so the
/// app learns how the user's own services ended but nothing about system services.
public struct SystemExitWatcher: ExitWatcher {
    // MARK: - Initialization
    public init() {}

    // MARK: - Methods
    public func watch(pid: pid_t) -> @Sendable () -> Int32? {
        guard let queue = ExitQueue(pid: pid) else { return { nil } }
        return { queue.status() }
    }
}

/// One kernel queue for one process. It is closed when nobody asks any more.
private final class ExitQueue: Sendable {
    // MARK: - Properties
    private let descriptor: Int32
    private let known = Mutex<Int32?>(nil)

    // MARK: - Initialization
    init?(pid: pid_t) {
        descriptor = kqueue()
        guard descriptor >= 0 else { return nil }
        var request = kevent(ident: UInt(pid), filter: Int16(EVFILT_PROC), flags: UInt16(EV_ADD | EV_ONESHOT),
                             fflags: NOTE_EXIT | UInt32(NOTE_EXITSTATUS), data: 0, udata: nil)
        // Deinit runs after this too, because every property is set. It closes the queue.
        guard kevent(descriptor, &request, 1, nil, 0, nil) == 0 else { return nil }
    }

    deinit { if descriptor >= 0 { close(descriptor) } }

    // MARK: - Methods
    /// Doesn't wait. The kernel reports the exit once, so the answer is kept.
    func status() -> Int32? {
        known.withLock { known in
            var event = kevent(), now = timespec()
            if known == nil, kevent(descriptor, nil, 0, &event, 1, &now) == 1, event.flags & UInt16(EV_ERROR) == 0 {
                known = Int32(truncatingIfNeeded: event.data)
            }
            return known
        }
    }
}
