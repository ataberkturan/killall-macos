import AppKit
import OSLog
import RestartCore
import ServiceControl

/// Creates the services and the store, and hands them to the interface.
final class AppDelegate: NSObject, NSApplicationDelegate {
    // MARK: - Properties
    private var statusItem: StatusItemController?

    // MARK: - Methods
    func applicationDidFinishLaunching(_ notification: Notification) {
        let helper = HelperClient()
        #if DEBUG
        // For development: `KillallMac --unregister-helper` takes the helper out of System Settings again.
        if CommandLine.arguments.contains("--unregister-helper") {
            Task {
                await helper.unregister()
                NSApp.terminate(nil)
            }
            return
        }
        #endif
        do {
            let catalog = try Catalog.bundled()
            let lookup = SystemProcessLookup()
            let stopper = ServiceStopper(lookup: lookup, signals: SystemSignalSender(), isTrusted: isAppleCode)
            let service = SystemRestartService(catalog: catalog, lookup: lookup, stopper: stopper, helper: helper, user: getuid())
            let store = RestartStore(catalog: catalog, service: service, loginItem: SystemLoginItem())
            statusItem = StatusItemController(store: store, menuState: MenuState(catalog: catalog, search: service.search))
            // The first look also reads every launchd property list: about 50 ms, more when the files aren't cached.
            Task { await store.refresh() }
        } catch {
            Logger(subsystem: "com.ataberkturan.killall-macos", category: "launch")
                .fault("The service catalog could not be read: \(error)")
            NSApp.terminate(nil)
        }
    }
}
