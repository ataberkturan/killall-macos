import AppKit
import RestartCore

/// Owns the menu bar item and its menu, and redraws the menu when the store changes.
final class StatusItemController: NSObject {
    // MARK: - Properties
    let store: RestartStore
    let icon: StatusIcon
    let menu = NSMenu()
    let searchRow = SearchFieldView()
    let content = MenuContentView()
    var menuState: MenuState
    var searchAnnouncement: Task<Void, Never>?
    /// True while the menu's own Down key carries the highlight past the content. See `goDown`.
    var isGoingToStandardItems = false
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let openAtLogin = NSMenuItem()

    // MARK: - Initialization
    init(store: RestartStore, menuState: MenuState) {
        self.store = store
        self.menuState = menuState
        icon = StatusIcon(button: statusItem.button)
        super.init()

        searchRow.field.delegate = self
        content.onPoint = { [weak self] in self?.select($0) }
        content.onPress = { [weak self] in self?.activate($0) }
        buildMenu()
        statusItem.menu = menu
        observeRestarts()
    }

    // MARK: - Methods
    func showContent() { content.show(menuState, store: store) }

    func announceHome() { announce(String(localized: "Favorites and Categories")) }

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
            closeMenu { $0.choose(service) }
        case .restartAll(let category):
            closeMenu { $0.restartAll(in: category) }
        }
    }

    private func select(_ index: Int?) {
        menuState.select(index)
        content.select(menuState.selection)
    }

    /// Alerts and results only make sense once the menu is gone.
    private func closeMenu(then action: @escaping (StatusItemController) -> Void) {
        menu.cancelTracking()
        Task { action(self) }
    }

    /// A restart can end while the menu is open, and its row must not keep saying "Restarting…".
    private func observeRestarts() {
        let changes = Observations { [store] in store.restarting }
        Task { [weak self] in
            for await _ in changes { self?.showContent() }
        }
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
        let about = NSMenuItem(title: String(localized: "About \(appName)"), action: #selector(showAbout), keyEquivalent: "")
        let quit = NSMenuItem(title: String(localized: "Quit \(appName)"), action: #selector(NSApplication.terminate), keyEquivalent: "q")
        openAtLogin.target = self
        about.target = self
        quit.target = NSApp
        [openAtLogin, about, quit].forEach(menu.addItem)
    }

    /// Preview only: the checkmark changes, but nothing is registered with macOS yet.
    @objc private func toggleOpenAtLogin() { openAtLogin.state = openAtLogin.state == .on ? .off : .on }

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
        store.refresh()
        isGoingToStandardItems = false
        showContent()
        (NSApp as? MenuApplication)?.onMenuKeyDown = { [weak self] in self?.handleKey($0) ?? false }
    }

    func menuDidClose(_ menu: NSMenu) { (NSApp as? MenuApplication)?.onMenuKeyDown = nil }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) { keepKeyboardInSearch(whileHighlighting: item) }
}
