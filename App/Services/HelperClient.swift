import Foundation
import OSLog
import RestartCore
import ServiceControl
import ServiceManagement

/// The app's side of the privileged helper: registers the launch daemon and talks to it over XPC.
///
/// An actor, so that nothing here runs on the main thread: `SMAppService.status` and `register()` are
/// synchronous calls to another process.
actor HelperClient: PrivilegedHelper {
    // MARK: - Properties
    /// The helper's own budget is 5 seconds (3 for `SIGTERM`, 2 for `SIGKILL`).
    private static let stopTimeout: Duration = .seconds(10)
    private static let handshakeTimeout: Duration = .seconds(3)
    #if DEBUG
    private static let allowsDevelopmentSigning = true
    #else
    private static let allowsDevelopmentSigning = false
    #endif

    private let log = Logger(subsystem: HelperConstants.appIdentifier, category: "helper")
    private let daemon = SMAppService.daemon(plistName: HelperConstants.plistName)
    private let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
    /// Checked once: an ad hoc build can never satisfy the helper, so it doesn't register one.
    private let isSupportedBuild = HelperConstants.isRunningCode(
        satisfying: HelperConstants.clientRequirement(allowsDevelopmentSigning: HelperClient.allowsDevelopmentSigning))
    private var connection: NSXPCConnection?
    /// Counts connections, so that a late invalidation of an old one can't drop its successor.
    private var connectionNumber = 0
    /// Registering again can cost the administrator's approval, so it is tried once per launch.
    private var hasRepaired = false
    /// What `status()` says while the helper is being registered anew. In between, macOS says "not registered", and an
    /// approval page or a menu row would take that for the truth.
    private var statusWhileRenewing: HelperStatus?
    /// macOS turned the last registration down, so launchd may not have the helper even when the status is "enabled".
    private var wasRefused = false
    /// Shared by requests that overlap, so that one can't drop the connection another is waiting on.
    private var connecting: Task<Bool, Never>?
    private var stopsInFlight = 0

    // MARK: - PrivilegedHelper
    func status() -> HelperStatus {
        guard isSupportedBuild else { return .unsupportedBuild }
        return statusWhileRenewing ?? currentStatus()
    }

    private func currentStatus() -> HelperStatus {
        switch daemon.status {
        case .enabled:
            // Allowed since it was refused. Registering once more hands it to launchd, and does nothing if it is there.
            if wasRefused { registerDaemon() }
            return wasRefused ? .requiresApproval : .enabled
        case .requiresApproval: return .requiresApproval
        case .notRegistered, .notFound: return .notRegistered
        @unknown default: return .notRegistered
        }
    }

    func register() {
        // The renewal registers by itself, and a request in between would start its wait again.
        guard isSupportedBuild, statusWhileRenewing == nil else { return }
        registerDaemon()
    }

    /// When the switch in System Settings was turned off and on again, macOS 27.0.1 keeps refusing the helper: it allows
    /// the helper's own record, but still answers `requiresApproval`. Registering anew clears that.
    func renewRegistration() async {
        guard isSupportedBuild else { return }
        await registerAnew(showing: .requiresApproval)
    }

    func openSettings() {
        guard isSupportedBuild else { return }
        SMAppService.openSystemSettingsLoginItems()
    }

    func stop(label: String) async -> HelperReply? {
        guard status() == .enabled, await connect() else { return nil }
        stopsInFlight += 1
        defer { stopsInFlight -= 1 }
        let raw: Int? = await call(timeout: Self.stopTimeout) { helper, reply in helper.stopService(label: label, reply: reply) }
        return raw.flatMap(HelperReply.init(rawValue:))
    }

    /// Removes the helper from the system. Development only; people turn it off in System Settings.
    func unregister() async {
        dropConnection()
        do {
            try await daemon.unregister()
        } catch {
            log.notice("Unregistering the helper: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Connection
    private func connect() async -> Bool {
        if let connecting { return await connecting.value }
        let task = Task { await establish() }
        connecting = task
        defer { connecting = nil }
        return await task.value
    }

    /// True when a helper of this build answers. One repair is tried: registering again, which macOS requires
    /// after the app, and with it the helper's executable, has been updated.
    private func establish() async -> Bool {
        if await handshake() { return true }
        // Registering again ends the running helper, which may be in the middle of stopping something.
        guard !hasRepaired, stopsInFlight == 0 else { return false }
        hasRepaired = true
        log.notice("The helper didn't answer with this build. Registering it again.")
        await registerAnew(showing: .enabled)
        guard status() == .enabled else { return false }
        return await handshake()
    }

    /// Two tries. A helper of another build exits when it hears ours, and an idle helper may have been
    /// exiting just as the message arrived. Either way launchd starts the one in this bundle for the second try.
    private func handshake() async -> Bool {
        for _ in 0..<2 {
            let theirs: String? = await call(timeout: Self.handshakeTimeout) { [build] helper, reply in
                helper.handshake(build: build, reply: reply)
            }
            if theirs == build { return true }
            dropConnection()
            try? await Task.sleep(for: .milliseconds(500))
        }
        return false
    }

    /// macOS answers `unregister()` at once but applies it about half a second after the last request. Until then it
    /// refuses to register the helper, and every further request starts that wait again. So this leaves it alone for a
    /// second. While the switch is off this ends with `requiresApproval`.
    private func registerAnew(showing status: HelperStatus) async {
        guard statusWhileRenewing == nil else { return }
        statusWhileRenewing = status
        defer { statusWhileRenewing = nil }
        dropConnection()
        for _ in 0..<3 {
            try? await daemon.unregister()
            try? await Task.sleep(for: .seconds(1))
            registerDaemon()
            if currentStatus() != .notRegistered { return }
        }
    }

    private func registerDaemon() {
        do {
            try daemon.register()
            wasRefused = false
        } catch let error as NSError where error.code == kSMErrorAlreadyRegistered {
            wasRefused = false
        } catch {
            wasRefused = true
            // Expected until an administrator allows it: kSMErrorLaunchDeniedByUser. The status says the rest.
            log.notice("Registering the helper: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func openConnection() -> NSXPCConnection {
        if let connection { return connection }
        let new = NSXPCConnection(machServiceName: HelperConstants.helperIdentifier, options: .privileged)
        new.remoteObjectInterface = NSXPCInterface(with: HelperProtocol.self)
        new.setCodeSigningRequirement(HelperConstants.helperRequirement(allowsDevelopmentSigning: Self.allowsDevelopmentSigning))
        // Interrupted means the helper exited, which it does when idle. The connection starts it again on the
        // next message. Invalidated is final.
        connectionNumber += 1
        new.invalidationHandler = { [weak self, connectionNumber] in
            Task { await self?.forget(connectionNumber) }
        }
        new.activate()
        connection = new
        return new
    }

    private func forget(_ number: Int) {
        if number == connectionNumber { connection = nil }
    }

    private func dropConnection() {
        connection?.invalidate()
        connection = nil
    }

    /// Sends one message and waits for its reply, an XPC error or the timeout, whichever comes first.
    private func call<Value: Sendable>(
        timeout: Duration, _ send: @escaping @Sendable (any HelperProtocol, @escaping @Sendable (Value) -> Void) -> Void
    ) async -> Value? {
        let connection = openConnection()
        let answer = SingleAnswer<Value>()
        let timer = Task {
            try? await Task.sleep(for: timeout)
            answer.resume(nil)
        }
        defer { timer.cancel() }
        return await withCheckedContinuation { continuation in
            answer.wait(with: continuation)
            let proxy = connection.remoteObjectProxyWithErrorHandler { [log] error in
                log.error("Helper connection: \(error.localizedDescription, privacy: .public)")
                answer.resume(nil)
            }
            guard let helper = proxy as? any HelperProtocol else { return answer.resume(nil) }
            send(helper) { answer.resume($0) }
        }
    }
}
