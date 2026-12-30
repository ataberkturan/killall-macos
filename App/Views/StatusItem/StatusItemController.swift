import AppKit
import RestartCore

/// Owns the menu bar item and its menu, and redraws the menu when the store changes.
final class StatusItemController: NSObject {
    // MARK: - Properties
    let store: RestartStore
    let icon: StatusIcon
    let alerts: RestartAlerts
    /// A service that needs the helper was chosen. Returns false when this build can't use the helper.
    var onApprovalNeeded: () -> Bool = { false }
    let menu = NSMenu()
    let searchRow = SearchFieldView()
    let content = MenuContentView()
    var menuState: MenuState
    var searchAnnouncement: Task<Void, Never>?
    /// True while the menu's own Down key carries the highlight past the content. See `goDown`.
    var isGoingToStandardItems = false
    /// True from a click that changes the screen until the next click that isn't part of the same double click.
    /// Until then no click reaches the new screen.
    private var isIgnoringRepeatedClicks = false
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let openAtLogin = NSMenuItem()
    private let update = NSMenuItem()

    // MARK: - Initialization
    init(store: RestartStore, menuState: MenuState, alerts: RestartAlerts) {
        self.store = store
        self.menuState = menuState
        self.alerts = alerts
        icon = StatusIcon(button: statusItem.button)
        super.init()

        searchRow.field.delegate = self
        content.onPoint = { [weak self] in self?.select($0) }
        content.onClick = { [weak self] in self?.click($0) }
        content.onPress = { [weak self] in self?.activate($0) }
        buildMenu()
        statusItem.menu = menu
        // Without its menu the item sends this action instead.
        statusItem.button?.target = self
        statusItem.button?.action = #selector(bringAlertForward)
        alerts.onPresent = { [weak self] isPresented in self?.statusItem.menu = isPresented ? nil : self?.menu }
        alerts.isInstallingUpdate = { [weak store] in store?.isInstalling ?? false }
        observeStore()
    }

    // MARK: - Methods
    func showContent() { content.show(menuState, store: store) }

    func announceHome() { announce(String(localized: "Common Services and Categories")) }

    func activate(_ choice: MenuChoice) {
        guard store.isEnabled(choice) else { return }
        switch choice {
        case .category(let category):
            menuState.open(category)
            showContent()
            content.announceSelection(after: category.style.fullName)
        case .back:
            menuState.goBack()
            showContent()
            announceHome()
        case .service(let service):
            closeMenu { await $0.choose(service) }
        case .restartAll(let category):
            closeMenu { await $0.restartAll(in: category) }
        }
    }

    /// The menu isn't done with a click when the view gets it. If the screen changed right away, the menu would shrink under
    /// the pointer and the same click could reach a row of the new screen, or close the menu. So the screen changes after it.
    private func click(_ choice: MenuChoice) {
        guard !isIgnoringRepeatedClicks else { return }
        switch choice {
        case .category, .back:
            isIgnoringRepeatedClicks = true
            RunLoop.main.perform(inModes: [.common]) { [weak self] in
                MainActor.assumeIsolated { self?.activate(choice) }
            }
        case .service, .restartAll:
            activate(choice)
        }
    }

    private func handleEvent(_ event: NSEvent) -> Bool {
        event.type == .keyDown ? handleKey(event) : isRepeatedClick(event)
    }

    /// The second click of a double click on a tile would land on whatever the new screen put under the pointer:
    /// a service, Restart All or Quit.
    private func isRepeatedClick(_ event: NSEvent) -> Bool {
        if event.type == .leftMouseDown, event.clickCount <= 1 { isIgnoringRepeatedClicks = false }
        return isIgnoringRepeatedClicks
    }

    private func select(_ index: Int?) {
        menuState.select(index)
        content.select(menuState.selection)
    }

    /// Alerts and results only make sense once the menu is gone. An update waits until the last of them is over.
    private func closeMenu(then action: @escaping (StatusItemController) async -> Void) {
        menu.cancelTracking()
        Task { await store.holdingUpdates { await action(self) } }
    }

    /// A restart can end, and a look at the Mac can arrive, while the menu is open.
    private func observeStore() {
        let changes = store.changes(of: {
            StoreView(restarting: $0.restarting, availability: $0.availability, opensAtLogin: $0.opensAtLogin,
                      availableVersion: $0.availableVersion)
        })
        Task { [weak self] in
            for await view in changes {
                self?.openAtLogin.state = view.opensAtLogin ? .on : .off
                self?.showUpdate(to: view.availableVersion)
                self?.redrawFromStore()
            }
        }
    }

    private func showUpdate(to version: String?) {
        update.title = version.map { String(localized: "Update to \($0)…") } ?? String(localized: "Check for Updates…")
    }

    /// Drawing selects a row again, which would be a second highlight while the keyboard is on a standard item.
    private func redrawFromStore() {
        showContent()
        let isOnStandardItem = menu.highlightedItem.map { $0.view == nil } ?? false
        if isOnStandardItem || isGoingToStandardItems { content.select(nil) }
    }

    private func buildMenu() {
        menu.delegate = self
        menu.autoenablesItems = false
        for view in [searchRow, content] {
            let item = NSMenuItem()
            item.view = view
            menu.addItem(item)
        }
        menu.addItem(.separator())
        openAtLogin.title = String(localized: "Open at Login")
        openAtLogin.action = #selector(toggleOpenAtLogin)
        update.action = #selector(checkForUpdates)
        update.isEnabled = store.canUpdate
        let about = NSMenuItem(title: String(localized: "About \(appName)"), action: #selector(showAbout), keyEquivalent: "")
        let quit = NSMenuItem(title: String(localized: "Quit \(appName)"), action: #selector(NSApplication.terminate), keyEquivalent: "q")
        openAtLogin.target = self
        update.target = self
        about.target = self
        quit.target = NSApp
        [openAtLogin, update, about, quit].forEach(menu.addItem)
    }

    @objc private func toggleOpenAtLogin() {
        let isOn = !store.opensAtLogin
        Task { await alerts.setOpensAtLogin(isOn, in: store) }
    }

    @objc private func checkForUpdates() { store.checkForUpdates() }

    @objc private func bringAlertForward() { NSApp.bringForward() }

    @objc private func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(options: [.applicationName: appName])
    }
}

// MARK: - NSMenuDelegate
extension StatusItemController: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        searchRow.field.stringValue = ""
        menuState.reset()
        // The menu opens on what the last look found and redraws when this one arrives. See `observeStore`.
        Task { await store.refresh() }
        isGoingToStandardItems = false
        isIgnoringRepeatedClicks = false
        showContent()
        (NSApp as? MenuApplication)?.onMenuEvent = { [weak self] in self?.handleEvent($0) ?? false }
    }

    func menuDidClose(_ menu: NSMenu) {
        searchAnnouncement?.cancel()
        (NSApp as? MenuApplication)?.onMenuEvent = nil
    }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) { keepKeyboardInSearch(whileHighlighting: item) }
}

/// Everything the menu draws from the store, so that one observation covers all of it.
private struct StoreView {
    var restarting: Set<String>
    var availability: [String: Availability]
    var opensAtLogin: Bool
    var availableVersion: String?
}
