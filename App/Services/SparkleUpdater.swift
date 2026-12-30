import AppKit
import RestartCore
import ServiceControl
import Sparkle

/// Finds, verifies and installs new versions with Sparkle. The only file that knows Sparkle.
///
/// The daily check never opens a window: it only reports the version, and the menu item is the reminder. Choosing the item
/// checks again, so the window offers the newest version, or one that was already downloaded.
final class SparkleUpdater: NSObject, UpdateService {
    // MARK: - Properties
    var onVersionChange: (String?) -> Void = { _ in }
    var onInstall: (@escaping @MainActor () -> Void) -> Void = { $0() }
    /// Another app was in use when the person asked for the update window.
    private var givesFocusBack = false
    /// The person asked for a check while Sparkle couldn't take it.
    private var isCheckWaiting = false
    private var readiness: NSKeyValueObservation?
    /// Sparkle keeps only weak references to its delegates, so whoever creates this object has to keep it.
    private lazy var controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)

    // MARK: - Initialization
    /// Nil for a copy that isn't signed with Developer ID: Sparkle is not even started.
    static func ifSupported() -> SparkleUpdater? {
        let requirement = HelperConstants.clientRequirement(allowsDevelopmentSigning: false)
        return HelperConstants.isRunningCode(satisfying: requirement) ? SparkleUpdater() : nil
    }

    private override init() { super.init() }

    // MARK: - Methods
    func start() {
        // No delegate method covers every wait: Sparkle is also busy for a moment while it schedules the next daily check.
        readiness = controller.updater.observe(\.canCheckForUpdates, options: .new) { [weak self] _, change in
            guard change.newValue == true else { return }
            // Sparkle isn't done with its own change yet.
            Task { @MainActor in
                if let self, self.isCheckWaiting { self.checkForUpdates() }
            }
        }
        controller.startUpdater()
    }

    func checkForUpdates() {
        // Sparkle ignores a request while its daily check is loading, so that one waits. Coming forward right away would take
        // the keyboard without showing a window.
        isCheckWaiting = !controller.updater.canCheckForUpdates
        guard !isCheckWaiting else { return }
        // The item can be chosen again while the window is open, and then this app is the active one.
        if !NSApp.isActive { givesFocusBack = true }
        NSApp.bringForward()
        controller.checkForUpdates(nil)
    }
}

// MARK: - SPUUpdaterDelegate
extension SparkleUpdater: SPUUpdaterDelegate {
    /// Ends the daily check as soon as it has found something. Sparkle would otherwise wait for an answer to the update and
    /// not look again until then. It doesn't log a "no update" error as a failure, and it doesn't call
    /// `updaterDidNotFindUpdate` after this one, so the version stays.
    func updater(_ updater: SPUUpdater, shouldProceedWithUpdate updateItem: SUAppcastItem, updateCheck: SPUUpdateCheck) throws {
        guard updateCheck == .updatesInBackground else { return }
        onVersionChange(updateItem.displayVersionString)
        throw NSError(domain: SUSparkleErrorDomain, code: Int(SUError.noUpdateError.rawValue))
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) { onVersionChange(item.displayVersionString) }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: any Error) { onVersionChange(nil) }

    func updater(_ updater: SPUUpdater, userDidMake choice: SPUUserUpdateChoice, forUpdate updateItem: SUAppcastItem, state: SPUUserUpdateState) {
        if choice == .skip { onVersionChange(nil) }
    }

    func updater(_ updater: SPUUpdater, shouldPostponeRelaunchForUpdate item: SUAppcastItem, untilInvokingBlock installHandler: @escaping () -> Void) -> Bool {
        // Not right away: Sparkle has to hear "postponed" before the handler may run.
        Task { onInstall { installHandler() } }
        return true
    }
}

// MARK: - SPUStandardUserDriverDelegate
extension SparkleUpdater: SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }

    /// The daily check still gets here with an update that was already downloaded, because Sparkle resumes that one without
    /// asking `shouldProceedWithUpdate`. It stays quiet too, and choosing the menu item shows it.
    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool { false }

    /// Sparkle logs an error without this method. There is nothing to do: `didFindValidUpdate` has changed the menu item.
    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {}

    func standardUserDriverWillFinishUpdateSession() {
        if givesFocusBack { NSApp.giveFocusBack() }
        givesFocusBack = false
    }
}
