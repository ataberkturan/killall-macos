/// Everything the app needs from macOS: which services can be restarted, finding them and restarting them.
///
/// It does the work and keeps no app state. `RestartStore` holds the state.
public protocol RestartService: Sendable {
    /// Reads the process table and the helper's status. Takes a few milliseconds and never runs on the main thread.
    func scan() async -> ServiceSnapshot
    /// Catalog services first, then running services outside the catalog as of the last scan.
    func search(_ query: String) -> [Service]
    func restart(_ service: Service) async -> RestartOutcome
    /// The helper's status alone, without reading the process table.
    func helperStatus() async -> HelperStatus
    /// Registers the helper and, if someone still has to allow it, opens System Settings there.
    func requestHelperApproval() async
    /// Lets an approval take effect that macOS has recorded but not applied to the helper.
    func renewHelperRegistration() async
}
