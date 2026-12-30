import AppKit
import RestartCore

/// Shows the onboarding, remembers how far it got and watches for the approval. The page order is in `OnboardingState`.
final class OnboardingWindowController: NSObject {
    // MARK: - Properties
    private static let systemSettings = "com.apple.systempreferences"
    /// The approval arrived while its page was open.
    var onApproved: () -> Void = {}
    private let store: RestartStore
    private let alerts: RestartAlerts
    private let previewServices: [Service]
    private let progress: any OnboardingProgressService
    private let window = OnboardingWindow()
    private var state: OnboardingState?
    private var pageView: OnboardingPageView?
    private let openAtLogin = NSButton(checkboxWithTitle: String(localized: "Open at login"), target: nil, action: nil)
    private var approvalWatch: Task<Void, Never>?
    /// Someone went to System Settings while the approval page was open, with its button or by themselves.
    private var isInSystemSettings = false
    /// One renewal for each visit to System Settings. Clicking the window again must not take the helper out of the list
    /// while someone is looking for its switch.
    private var needsRenewal = false
    private var preview: MenuPreviewView?
    private var hasPlayedPreview = false

    // MARK: - Initialization
    init(store: RestartStore, alerts: RestartAlerts, catalog: Catalog, progress: any OnboardingProgressService) {
        self.store = store
        self.alerts = alerts
        self.progress = progress
        previewServices = ["coreaudiod", "systemsoundserverd"].compactMap(catalog.service)
        super.init()
        window.delegate = self
        openAtLogin.target = self
        openAtLogin.action = #selector(toggleOpenAtLogin)
        observeLoginItem()
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(appActivated), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        workspace.addObserver(self, selector: #selector(appQuit), name: NSWorkspace.didTerminateApplicationNotification, object: nil)
    }

    // MARK: - Methods
    /// Call it after the store has looked at the Mac once.
    func showAtLaunch() {
        // A service was chosen before that look ended, so the window is already there.
        guard state == nil else { return }
        if let state = OnboardingState.atLaunch(progress: progress.load(), helper: store.helper, loginItem: store.loginItem) {
            open(state)
        } else {
            progress.save(.finished)
        }
    }

    /// Asks for the approval because a service needs it. Returns false when this build can't use the helper.
    func showApproval() -> Bool {
        guard let state = OnboardingState.forChosenService(helper: store.helper) else { return false }
        open(state)
        return true
    }

    private func open(_ newState: OnboardingState) {
        if !window.isVisible { window.center() }
        change { $0 = newState }
        window.makeKeyAndOrderFront(nil)
        NSApp.bringForward()
    }

    // MARK: - Pages
    private func change(_ update: (inout OnboardingState?) -> Void) {
        let old = state
        update(&state)
        guard let state, state != old else { return }
        progress.save(state.progress)
        // Only the line about the approval changes, so the button that was just pressed keeps its place and the focus.
        if state.page == .approval, old?.page == .approval { showStatus(of: state.request) } else { draw(state) }
        if state.page == .approval { watchForApproval() } else { stopWatching() }
    }

    private func showStatus(of request: ApprovalRequest) {
        let status = OnboardingPageView.Content.Status(request)
        pageView?.show(status)
        announce(status.text)
    }

    private func draw(_ state: OnboardingState) {
        preview?.stop()
        preview = nil
        let page = OnboardingPageView(content(for: state), onPrimary: { [weak self] in self?.pressPrimary() },
                                      onSecondary: { [weak self] in self?.pressSecondary() })
        pageView = page
        window.contentView = page
        window.ignoreRepeatedInput()
        // Return already presses the main button, so it needs no focus ring. Tab starts with the control after this view,
        // the topmost one. The window works out the order by itself only for the first page.
        window.initialFirstResponder = page
        window.recalculateKeyViewLoop()
        window.makeFirstResponder(nil)
        NSAccessibility.post(element: window, notification: .layoutChanged, userInfo: [.uiElements: [page.title]])
        fadeIn(page)
        guard !hasPlayedPreview, let preview else { return }
        hasPlayedPreview = true
        preview.play()
    }

    private func fadeIn(_ page: NSView) {
        guard window.isVisible, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        page.alphaValue = 0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            page.animator().alphaValue = 1
        }
    }

    private func content(for state: OnboardingState) -> OnboardingPageView.Content {
        switch state.page {
        case .purpose:
            return .purpose()
        case .usage:
            let picture = MenuPreviewView(services: previewServices)
            preview = picture
            return .usage(picture: picture)
        case .approval:
            return .approval(state.request)
        case .ready:
            return .ready(helper: store.helper, entry: state.entry, checkbox: openAtLogin)
        }
    }

    private func pressPrimary() {
        switch state?.page {
        case .purpose, .usage: change { [store] in $0?.advance(helper: store.helper) }
        case .approval: requestApproval()
        case .ready: window.performClose(nil)
        case nil: break
        }
    }

    private func pressSecondary() {
        if state?.canGoBack == true { change { $0?.goBack() } } else { window.performClose(nil) }
    }

    // MARK: - Approval
    private func requestApproval() {
        pageView?.primaryButton.isEnabled = false
        Task {
            await store.requestHelperApproval()
            pageView?.primaryButton.isEnabled = true
            update { $0.requestEnded(helper: $1) }
        }
    }

    /// macOS doesn't say when the switch is turned on, so its state is read once a second while the page is open.
    private func watchForApproval() {
        guard approvalWatch == nil else { return }
        approvalWatch = Task { [weak self, store] in
            while !Task.isCancelled {
                await store.refreshHelperStatus()
                guard !Task.isCancelled else { return }
                self?.update { $0.helperChanged(to: $1) }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// Someone is back from System Settings and the approval still isn't there. Either the switch is off, or macOS hasn't
    /// applied it to the helper. The two look the same from here, and renewing is harmless in the first case.
    private func renewIfWaiting() {
        guard needsRenewal, state?.page == .approval, state?.request == .waiting else { return }
        needsRenewal = false
        // The button would open System Settings again, although the switch may be on already.
        pageView?.primaryButton.isEnabled = false
        Task {
            await store.renewHelperRegistration()
            pageView?.primaryButton.isEnabled = true
            update { $0.requestEnded(helper: $1) }
        }
    }

    private func isAboutSystemSettings(_ notification: Notification) -> Bool {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        return app?.bundleIdentifier == Self.systemSettings
    }

    @objc private func appActivated(_ notification: Notification) {
        guard state?.page == .approval, isAboutSystemSettings(notification) else { return }
        isInSystemSettings = true
        needsRenewal = true
    }

    @objc private func appQuit(_ notification: Notification) {
        guard isAboutSystemSettings(notification) else { return }
        renewIfWaiting()
        // macOS goes back to the app used before, never to a menu bar app, and would leave the window behind that one.
        guard isInSystemSettings, window.isVisible else { return }
        isInSystemSettings = false
        window.makeKeyAndOrderFront(nil)
        NSApp.bringForward()
    }

    private func stopWatching() {
        approvalWatch?.cancel()
        approvalWatch = nil
    }

    /// The window stays where it is and doesn't take the focus: System Settings is in use at that moment.
    private func update(_ apply: (inout OnboardingState, HelperStatus) -> Bool) {
        var hasArrived = false
        change { state in
            guard var new = state else { return }
            hasArrived = apply(&new, store.helper)
            state = new
        }
        if hasArrived { onApproved() }
    }

    // MARK: - Open at Login
    private func observeLoginItem() {
        let changes = Observations { [store] in store.opensAtLogin }
        Task { [weak self] in
            for await isOn in changes { self?.openAtLogin.state = isOn ? .on : .off }
        }
    }

    @objc private func toggleOpenAtLogin() {
        let isOn = openAtLogin.state == .on
        Task {
            await alerts.setOpensAtLogin(isOn, in: store)
            // The store doesn't change when this failed, and then nothing else puts the checkbox back.
            openAtLogin.state = store.opensAtLogin ? .on : .off
        }
    }
}

// MARK: - NSWindowDelegate
extension OnboardingWindowController: NSWindowDelegate {
    /// The person closed it, in whichever way: the onboarding is over and never opens by itself again.
    ///
    /// Not in `windowWillClose`: that also runs when the app quits, and macOS quits it when its switch in System Settings
    /// is turned off. The approval has to be there again after that.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        progress.save(.finished)
        return true
    }

    func windowDidBecomeKey(_ notification: Notification) { renewIfWaiting() }

    func windowWillClose(_ notification: Notification) {
        stopWatching()
        preview?.stop()
        isInSystemSettings = false
        needsRenewal = false
        state = nil
        NSApp.giveFocusBack()
    }
}
