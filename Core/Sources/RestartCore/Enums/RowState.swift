/// The state a service's row shows.
public enum RowState: Equatable, Sendable { case ready, restarting, needsHelper, notRunning, missing, locked }

// MARK: - RowState Extension
extension RowState {
    // MARK: - Initialization
    /// Locked wins over missing, which wins over a restart in flight. Without the last rule a service the
    /// app just stopped would read "Not Running".
    init(_ service: Service, availability: Availability, isRestarting: Bool) {
        self = switch availability {
        case _ where service.risk == .locked: .locked
        case .missing: .missing
        case _ where isRestarting: .restarting
        case .ready: .ready
        case .needsHelper: .needsHelper
        case .notRunning: .notRunning
        }
    }
}
