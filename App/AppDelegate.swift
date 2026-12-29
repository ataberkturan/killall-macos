import AppKit
import OSLog
import RestartCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            statusItem = StatusItemController(catalog: try Catalog.bundled())
        } catch {
            Logger(subsystem: "com.ataberkturan.killall-macos", category: "launch")
                .fault("The service catalog could not be read: \(error)")
            NSApp.terminate(nil)
        }
    }
}
