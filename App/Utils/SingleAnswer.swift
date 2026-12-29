import Synchronization

/// Resumes a continuation exactly once, whichever of reply, error and timeout arrives first.
nonisolated final class SingleAnswer<Value: Sendable>: Sendable {
    // MARK: - Properties
    private enum State { case empty, waiting(CheckedContinuation<Value?, Never>), early(Value?), done }
    private let state = Mutex(State.empty)

    // MARK: - Methods
    func wait(with continuation: CheckedContinuation<Value?, Never>) {
        let early: Value?? = state.withLock { state in
            if case .early(let value) = state {
                state = .done
                return .some(value)
            }
            state = .waiting(continuation)
            return nil
        }
        if let early { continuation.resume(returning: early) }
    }

    func resume(_ value: Value?) {
        let waiting: CheckedContinuation<Value?, Never>? = state.withLock { state in
            switch state {
            case .waiting(let continuation):
                state = .done
                return continuation
            case .empty:
                state = .early(value)
                return nil
            case .early, .done:
                return nil
            }
        }
        waiting?.resume(returning: value)
    }
}
