import Observation

// MARK: - RestartStore Extension
extension RestartStore {
    // MARK: - Methods
    /// What `value` returns now, and again after every change to the store it read. Changes made in one go arrive as one.
    /// `Observations` does the same, but only from macOS 26.
    public func changes<Value: Sendable>(of value: @escaping @MainActor (RestartStore) -> Value) -> AsyncStream<Value> {
        // Only the newest value counts: whoever is behind doesn't have to draw the ones in between.
        let (stream, continuation) = AsyncStream.makeStream(of: Value.self, bufferingPolicy: .bufferingNewest(1))
        observe(value, continuation)
        return stream
    }

    private func observe<Value: Sendable>(
        _ value: @escaping @MainActor (RestartStore) -> Value, _ continuation: AsyncStream<Value>.Continuation
    ) {
        let current = withObservationTracking { value(self) } onChange: { [weak self] in
            // This runs once, and before the property has its new value. So look again after the change, and keep watching.
            Task { @MainActor in self?.observe(value, continuation) }
        }
        continuation.yield(current)
    }
}
