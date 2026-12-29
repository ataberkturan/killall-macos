/// Everything the app needs from macOS: which services can be restarted, finding them and restarting them.
///
/// It does the work and keeps no app state. `RestartStore` holds the state.
public protocol RestartService: Sendable {
    /// By service id. A service without an entry is not running.
    func availability() -> [String: Availability]
    func search(_ query: String) -> [Service]
    func restart(_ service: Service) async -> RestartOutcome
}
