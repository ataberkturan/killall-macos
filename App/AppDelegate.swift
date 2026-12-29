import AppKit
import OSLog
import RestartCore

/// Creates the service and the store, and hands them to the interface.
final class AppDelegate: NSObject, NSApplicationDelegate {
    // MARK: - Properties
    private var statusItem: StatusItemController?

    // MARK: - Methods
    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            let catalog = try Catalog.bundled()
            let service = PreviewRestartService(catalog: catalog)
            let store = RestartStore(catalog: catalog, service: service)
            statusItem = StatusItemController(store: store, menuState: MenuState(catalog: catalog, search: service.search))
        } catch {
            Logger(subsystem: "com.ataberkturan.killall-macos", category: "launch")
                .fault("The service catalog could not be read: \(error)")
            NSApp.terminate(nil)
        }
    }
}
