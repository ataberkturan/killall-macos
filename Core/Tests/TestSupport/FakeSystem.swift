import Darwin
import Synchronization
import ServiceControl

/// A scripted process table with its own clock. Nothing here touches a real process.
public final class FakeSystem: ProcessLookup, SignalSender, ExitWatcher, Sendable {
    public struct Behavior: Sendable {
        /// Seconds after the signal at which the process exits. Nil: it ignores the signal.
        public var exitsAfterTerm: Double? = 0
        public var exitsAfterKill: Double? = 0
        /// Seconds after the exit at which launchd starts a new instance. Nil: it stays stopped.
        public var returnsAfter: Double?
        public var signalError: Int32 = 0
        /// What `SIGTERM` leaves behind, as `wait` reports it: 0 for a clean exit, 15 for dying of the signal.
        public var termStatus: Int32 = SIGTERM

        public init(exitsAfterTerm: Double? = 0, exitsAfterKill: Double? = 0, returnsAfter: Double? = nil, signalError: Int32 = 0,
                    termStatus: Int32 = SIGTERM) {
            self.exitsAfterTerm = exitsAfterTerm
            self.exitsAfterKill = exitsAfterKill
            self.returnsAfter = returnsAfter
            self.signalError = signalError
            self.termStatus = termStatus
        }
    }

    private struct State: Sendable {
        /// Milliseconds, so that a hundred 100 ms sleeps are exactly ten seconds.
        var now = 0
        var processes: [RunningProcess] = []
        var behaviors: [String: Behavior] = [:]
        /// Wins over the path's behavior, for one stubborn instance among several.
        var instanceBehaviors: [pid_t: Behavior] = [:]
        var exits: [(at: Int, identity: ProcessIdentity, status: Int32)] = []
        var statuses: [ProcessIdentity: Int32] = [:]
        var arrivals: [(at: Int, process: RunningProcess)] = []
        var signals: [(signal: Int32, pid: pid_t)] = []
        var nextPID: pid_t = 5000

        func behavior(of process: RunningProcess) -> Behavior { instanceBehaviors[process.pid] ?? behaviors[process.path] ?? Behavior() }
    }

    private let state = Mutex(State())

    public init() {}

    public var signals: [(signal: Int32, pid: pid_t)] { state.withLock { $0.signals } }
    /// Seconds.
    public var now: Double { state.withLock { Double($0.now) / 1000 } }

    @discardableResult
    public func add(_ path: String, pid: pid_t, uid: uid_t = 501, parent: pid_t = 1, zombie: Bool = false,
             _ behavior: Behavior = Behavior()) -> RunningProcess {
        state.withLock { state in
            let identity = ProcessIdentity(pid: pid, startTime: UInt64(state.now) * 1000 + 1)
            let process = RunningProcess(identity: identity, path: path, uid: uid, parent: parent, isZombie: zombie)
            state.processes.append(process)
            state.behaviors[path] = behavior
            return process
        }
    }

    /// Gives one instance its own reaction.
    public func script(pid: pid_t, _ behavior: Behavior) { state.withLock { $0.instanceBehaviors[pid] = behavior } }

    /// launchd starts an instance by itself, some seconds from now.
    public func arrive(_ path: String, pid: pid_t, uid: uid_t = 501, after delay: Double) {
        state.withLock { state in
            let time = state.now + Int(delay * 1000)
            let identity = ProcessIdentity(pid: pid, startTime: UInt64(time) * 1000 + 1)
            state.arrivals.append((time, RunningProcess(identity: identity, path: path, uid: uid, parent: 1)))
        }
    }

    public func replace(pid: pid_t, with process: RunningProcess) {
        state.withLock { state in
            state.processes.removeAll { $0.pid == pid }
            state.processes.append(process)
        }
    }

    /// The stopper's and the restart service's `sleep`. Time only moves here.
    public func sleep(_ duration: Duration) {
        state.withLock { state in
            state.now += Int(duration.components.seconds) * 1000 + Int(duration.components.attoseconds / 1_000_000_000_000_000)
            Self.settle(&state)
        }
    }

    public func all() -> [RunningProcess] { state.withLock { $0.processes } }

    public func process(pid: pid_t) -> RunningProcess? {
        state.withLock { state in state.processes.first { $0.pid == pid } }
    }

    /// Like the kernel, it tells only about this user's processes.
    public func watch(pid: pid_t) -> @Sendable () -> Int32? {
        guard let process = process(pid: pid), process.uid == 501 else { return { nil } }
        return { self.state.withLock { $0.statuses[process.identity] } }
    }

    /// Records the signal and plays the process's scripted reaction. No system call is made.
    public func send(_ signal: Int32, to pid: pid_t) -> Int32 {
        state.withLock { state in
            state.signals.append((signal, pid))
            guard let process = state.processes.first(where: { $0.pid == pid }) else { return ESRCH }
            let behavior = state.behavior(of: process)
            guard behavior.signalError == 0 else { return behavior.signalError }
            if let delay = signal == SIGKILL ? behavior.exitsAfterKill : behavior.exitsAfterTerm {
                state.exits.append((state.now + Int(delay * 1000), process.identity, signal == SIGKILL ? SIGKILL : behavior.termStatus))
                Self.settle(&state)
            }
            return 0
        }
    }

    private static func settle(_ state: inout State) {
        for exit in state.exits where exit.at <= state.now {
            guard let process = state.processes.first(where: { $0.identity == exit.identity }) else { continue }
            state.processes.removeAll { $0.identity == exit.identity }
            state.statuses[exit.identity] = exit.status
            if let delay = state.behavior(of: process).returnsAfter {
                state.nextPID += 1
                let arrival = exit.at + Int(delay * 1000)
                let identity = ProcessIdentity(pid: state.nextPID, startTime: UInt64(arrival) * 1000 + 1)
                state.arrivals.append((arrival, RunningProcess(identity: identity, path: process.path, uid: process.uid, parent: 1)))
            }
        }
        state.exits.removeAll { $0.at <= state.now }
        state.processes += state.arrivals.filter { $0.at <= state.now }.map(\.process)
        state.arrivals.removeAll { $0.at <= state.now }
    }
}

extension ServiceStopper {
    public init(_ system: FakeSystem, isTrusted: @escaping @Sendable (RunningProcess) -> Bool = { _ in true }) {
        self.init(lookup: system, signals: system, isTrusted: isTrusted) { system.sleep($0) }
    }
}
