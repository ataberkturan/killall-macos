/// Finding and installing new versions of the app.
@MainActor
public protocol UpdateService: AnyObject {
    /// Called with the version people see when a newer one is found, and with nil when there is none or it was skipped.
    var onVersionChange: (String?) -> Void { get set }
    /// Called when the person has chosen to install. The app quits and relaunches once the closure is called.
    var onInstall: (@escaping @MainActor () -> Void) -> Void { get set }
    /// Opens the update window, or brings it forward.
    func checkForUpdates()
}
