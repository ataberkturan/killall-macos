import AppKit
import OSLog
import RestartCore
import ServiceControl

/// Creates the services and the store, and hands them to the interface.
final class AppDelegate: NSObject, NSApplicationDelegate {
    // MARK: - Properties
    private var statusItem: StatusItemController?
    private var onboarding: OnboardingWindowController?
    private var updater: SparkleUpdater?
    private var store: RestartStore?

    // MARK: - Methods
    func applicationDidFinishLaunching(_ notification: Notification) {
        let helper = HelperClient()
        #if DEBUG
        // For development: `KillAll --unregister-helper` turns the helper and Open at Login off again.
        // Either one makes the next launch skip the onboarding.
        if CommandLine.arguments.contains("--unregister-helper") {
            Task {
                await helper.unregister()
                try? await SystemLoginItem().setEnabled(false)
                NSApp.terminate(nil)
            }
            return
        }
        #endif
        do {
            let catalog = try Catalog.bundled()
            let lookup = SystemProcessLookup()
            let stopper = ServiceStopper(lookup: lookup, signals: SystemSignalSender(), isTrusted: isAppleCode)
            let service = SystemRestartService(catalog: catalog, lookup: lookup, exits: SystemExitWatcher(), stopper: stopper,
                                               helper: helper, user: getuid())
            let updater = SparkleUpdater.ifSupported()
            self.updater = updater
            let store = RestartStore(catalog: catalog, service: service, loginItem: SystemLoginItem(), updates: updater)
            self.store = store
            start(store: store, menuState: MenuState(catalog: catalog, search: service.search), catalog: catalog)
        } catch {
            Logger(subsystem: HelperConstants.appIdentifier, category: "launch")
                .fault("The service catalog could not be read: \(error)")
            NSApp.terminate(nil)
        }
    }

    /// Holds back the quit an update causes. Sparkle's installer goes on waiting for the app to exit, so cancelling loses nothing.
    /// `.terminateLater` would run the loop in a mode in which `RestartAlerts` can't open an alert.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let store, store.holdsQuit(until: { NSApp.terminate(nil) }) else { return .terminateNow }
        return .terminateCancel
    }

    private func start(store: RestartStore, menuState: MenuState, catalog: Catalog) {
        let alerts = RestartAlerts()
        let statusItem = StatusItemController(store: store, menuState: menuState, alerts: alerts)
        let onboarding = OnboardingWindowController(store: store, alerts: alerts, catalog: catalog, progress: SavedOnboardingProgress())
        statusItem.onApprovalNeeded = { [weak onboarding] in onboarding?.showApproval() ?? false }
        // System Settings is in front at that moment, so the menu bar says it worked too.
        onboarding.onApproved = { [weak statusItem] in statusItem?.showDone(String(localized: "System Services Allowed")) }
        self.statusItem = statusItem
        self.onboarding = onboarding
        Task {
            // The first look also reads every launchd property list: about 50 ms, more when the files aren't cached.
            await store.refresh()
            onboarding.showAtLaunch()
            updater?.start()
        }
    }
}
