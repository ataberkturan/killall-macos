import Darwin

public enum StopOutcome: Equatable, Sendable {
    /// Every instance that was running has exited.
    case stopped
    /// Nothing matched, so nothing was signalled.
    case notRunning
    /// The kernel refused the signal.
    case denied
    /// At least one instance survived `SIGKILL`.
    case didNotStop
}

/// Stops the processes of one job: `SIGTERM`, a wait, then `SIGKILL` for whatever is left.
///
/// The app runs it for the user's own processes and the helper for everything else. It never starts anything:
/// launchd does that.
public struct ServiceStopper: Sendable {
    // MARK: - Properties
    public var termTimeout: Duration = .seconds(3)
    public var killTimeout: Duration = .seconds(2)
    public var pollInterval: Duration = .milliseconds(100)

    private let lookup: any ProcessLookup
    private let signals: any SignalSender
    /// A last check on the process itself, on top of path, owner and parent. The real one requires Apple's signature.
    private let isTrusted: @Sendable (RunningProcess) -> Bool
    private let sleep: @Sendable (Duration) async -> Void

    // MARK: - Initialization
    public init(lookup: any ProcessLookup, signals: any SignalSender,
                isTrusted: @escaping @Sendable (RunningProcess) -> Bool,
                sleep: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }) {
        self.lookup = lookup
        self.signals = signals
        self.isTrusted = isTrusted
        self.sleep = sleep
    }

    // MARK: - Methods
    public func stop(_ target: ServiceTarget) async -> StopOutcome {
        let instances = lookup.all().filter(target.matches)
        guard !instances.isEmpty else { return .notRunning }

        var refusals = 0
        for instance in instances where send(SIGTERM, to: instance, of: target) == .refused { refusals += 1 }
        guard refusals < instances.count else { return .denied }
        if await haveExited(instances, within: termTimeout) { return .stopped }

        // A cancelled task makes every sleep return at once. Don't mistake that for the timeout.
        guard !Task.isCancelled else { return .didNotStop }
        for instance in instances where isRunning(instance) { _ = send(SIGKILL, to: instance, of: target) }
        return await haveExited(instances, within: killTimeout) ? .stopped : .didNotStop
    }

    private enum Delivery { case sent, gone, refused }

    /// Looks the PID up again first. If anything about it changed, it is a different process and is left alone.
    private func send(_ signal: Int32, to instance: RunningProcess, of target: ServiceTarget) -> Delivery {
        guard let current = lookup.process(pid: instance.pid), current.identity == instance.identity,
              target.matches(current) else { return .gone }
        guard isTrusted(current) else { return .refused }
        return switch signals.send(signal, to: current.pid) {
        case 0: .sent
        case ESRCH: .gone
        default: .refused
        }
    }

    private func isRunning(_ instance: RunningProcess) -> Bool {
        guard let current = lookup.process(pid: instance.pid) else { return false }
        return current.identity == instance.identity && !current.isZombie
    }

    private func haveExited(_ instances: [RunningProcess], within timeout: Duration) async -> Bool {
        var waited = Duration.zero
        while true {
            if !instances.contains(where: isRunning) { return true }
            guard waited < timeout, !Task.isCancelled else { return false }
            await sleep(pollInterval)
            waited += pollInterval
        }
    }
}
