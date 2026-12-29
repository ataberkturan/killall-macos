import AppKit
import RestartCore

/// Owns the menu bar item, its menu and what happens when something in it is chosen.
final class StatusItemController: NSObject, NSMenuDelegate, NSSearchFieldDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let searchRow = SearchFieldView()
    private let content = MenuContentView()
    private let openAtLogin = NSMenuItem()
    private let icon: StatusIcon
    private let services: PreviewServices
    private var model: MenuModel
    private var confirmed: Set<String> = []

    init(catalog: Catalog) {
        let services = PreviewServices(catalog: catalog)
        self.services = services
        model = MenuModel(catalog: catalog, search: services.search)
        icon = StatusIcon(button: statusItem.button)
        super.init()

        searchRow.field.delegate = self
        content.onPoint = { [weak self] in self?.select($0) }
        content.onPress = { [weak self] in self?.activate($0) }
        buildMenu()
        statusItem.menu = menu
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

    // MARK: Menu

    func menuWillOpen(_ menu: NSMenu) {
        searchRow.field.stringValue = ""
        model.reset()
        model.availability = services.availability
        content.show(model)
    }

    private func select(_ index: Int?) {
        model.select(index)
        content.select(model.selection)
    }

    private func activate(_ choice: MenuChoice) {
        guard model.isEnabled(choice) else { return }
        switch choice {
        case .category(let category):
            model.open(category)
            content.show(model)
        case .back:
            model.goBack()
            content.show(model)
        case .service(let service):
            closeMenu { $0.choose(service) }
        case .restartAll(let category):
            closeMenu { $0.restartAll(in: category) }
        }
    }

    /// Alerts and results only make sense once the menu is gone.
    private func closeMenu(then action: @escaping (StatusItemController) -> Void) {
        menu.cancelTracking()
        Task { action(self) }
    }

    // MARK: Search and keyboard

    func controlTextDidChange(_ notification: Notification) {
        model.setQuery(searchRow.field.stringValue)
        content.show(model)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveUp): move(.up)
        case #selector(NSResponder.moveDown): move(.down)
        case #selector(NSResponder.moveLeft) where isOnTile: move(.left)
        case #selector(NSResponder.moveRight) where isOnTile: move(.right)
        case #selector(NSResponder.insertNewline):
            if let selection = model.selection { activate(model.choices[selection]) }
        case #selector(NSResponder.cancelOperation):
            if model.escape() { menu.cancelTracking() } else {
                searchRow.field.stringValue = ""
                content.show(model)
            }
        default: return false
        }
        return true
    }

    private var isOnTile: Bool {
        guard let selection = model.selection, case .category = model.choices[selection] else { return false }
        return true
    }

    private func move(_ direction: MenuMove) {
        model.move(direction)
        content.select(model.selection)
        content.announceSelection()
    }

    // MARK: Restarting

    private func choose(_ service: Service) {
        if model.rowState(of: service) == .needsHelper {
            if RestartAlerts.askForApproval(service),
               let settings = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
                NSWorkspace.shared.open(settings)
            }
            return
        }
        let mustAsk = service.category == nil || (service.risk == .disruptive && !confirmed.contains(service.id))
        if mustAsk {
            guard RestartAlerts.confirm(service) else { return }
            confirmed.insert(service.id)
        }
        Task {
            begin([service], text: String(localized: "Restarting \(service.name)"))
            let outcome = await services.restart(service)
            model.restarting.remove(service.id)
            finish(outcome, of: service)
        }
    }

    private func restartAll(in category: ServiceCategory) {
        let targets = model.restartAllTargets(in: category)
        guard targets.count > 1 else { return targets.forEach(choose) }
        Task {
            begin(targets, text: String(localized: "Restarting \(targets.count) Services"))
            var failures: [(service: Service, reason: RestartFailure)] = []
            for service in targets {
                if case .failed(let reason) = await services.restart(service) { failures.append((service, reason)) }
                model.restarting.remove(service.id)
            }
            if failures.isEmpty {
                showDone(String(localized: "\(targets.count) Services Restarted"))
            } else {
                showIdleIfFinished()
                if failures.count == 1, let failure = failures.first {
                    RestartAlerts.showFailure(failure.service, failure.reason)
                } else {
                    RestartAlerts.showFailures(failures.map(\.service), restarted: targets.count - failures.count, in: category)
                }
            }
        }
    }

    private func begin(_ targets: [Service], text: String) {
        model.restarting.formUnion(targets.map(\.id))
        icon.showRestarting(text)
    }

    private func finish(_ outcome: PreviewServices.Outcome, of service: Service) {
        switch outcome {
        case .restarted: showDone(String(localized: "\(service.name) Restarted"))
        case .startsWhenNeeded: showDone(String(localized: "\(service.name) Starts When Needed"))
        case .failed(let reason):
            showIdleIfFinished()
            RestartAlerts.showFailure(service, reason)
        }
    }

    // With overlapping restarts the icon keeps its restarting state until the last one ends.
    private func showDone(_ text: String) { if model.restarting.isEmpty { icon.showDone(text) } }
    private func showIdleIfFinished() { if model.restarting.isEmpty { icon.showIdle() } }

    // MARK: Standard items

    /// Preview only: the checkmark changes, but nothing is registered with macOS yet.
    @objc private func toggleOpenAtLogin() { openAtLogin.state = openAtLogin.state == .on ? .off : .on }

    @objc private func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }
}
