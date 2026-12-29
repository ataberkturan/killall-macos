/// Everything the app needs from macOS: which services can be restarted, finding them and restarting them.
///
/// It does the work and keeps no app state. `RestartStore` holds the state.
public protocol RestartService: Sendable {
    /// Reads the process table and the helper's status. Takes a few milliseconds and never runs on the main thread.
    func scan() async -> ServiceSnapshot
    /// Catalog services first, then running services outside the catalog as of the last scan.
    func search(_ query: String) -> [Service]
    func restart(_ service: Service) async -> RestartOutcome
    /// Registers the helper and opens System Settings where an administrator allows it.
    func requestHelperApproval() async
}
