import Dispatch
import Foundation
import os

/// Exits the process once nothing has been asked of it for a while. launchd starts it again on demand.
final class IdleExit: Sendable {
    // MARK: - Properties
    private struct State { var working = 0; var generation = 0 }
    private let state = OSAllocatedUnfairLock(initialState: State())
    private static let timeout: DispatchTimeInterval = .seconds(10)

    // MARK: - Methods
    func begin() { state.withLock { $0.working += 1; $0.generation += 1 } }
    func end() { state.withLock { $0.working -= 1 }; touch() }
    func touch() { exitWhenIdle(after: Self.timeout) }

    func exitWhenIdle(after delay: DispatchTimeInterval) {
        let generation = state.withLock { $0.generation += 1; return $0.generation }
        DispatchQueue.global().asyncAfter(deadline: .now() + delay) { [state] in
            let isIdle = state.withLock { $0.working == 0 && $0.generation == generation }
            if isIdle { exit(EXIT_SUCCESS) }
        }
    }
}
