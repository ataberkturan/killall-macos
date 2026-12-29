/// Checks a condition right away and then again after every interval, until it holds or the time is up.
/// Returns whether it held. A cancelled task stops waiting.
public struct Poll: Sendable {
    // MARK: - Properties
    private let interval: Duration
    private let sleep: @Sendable (Duration) async -> Void

    // MARK: - Initialization
    public init(every interval: Duration = .milliseconds(100), sleep: @escaping @Sendable (Duration) async -> Void) {
        self.interval = interval
        self.sleep = sleep
    }

    // MARK: - Methods
    public func wait(for timeout: Duration, until condition: @Sendable () -> Bool) async -> Bool {
        var waited = Duration.zero
        while true {
            if condition() { return true }
            guard waited < timeout, !Task.isCancelled else { return false }
            await sleep(interval)
            waited += interval
        }
    }
}
