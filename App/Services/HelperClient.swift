import Foundation
import OSLog
import RestartCore
import ServiceControl
import ServiceManagement
import Synchronization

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
    /// Shared by requests that overlap, so that one can't drop the connection another is waiting on.
    private var connecting: Task<Bool, Never>?
    private var stopsInFlight = 0

    // MARK: - PrivilegedHelper
    func status() -> HelperStatus {
        guard isSupportedBuild else { return .unsupportedBuild }
        return switch daemon.status {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        case .notRegistered, .notFound: .notRegistered
        @unknown default: .notRegistered
        }
    }

    func requestApproval() {
        guard isSupportedBuild else { return }
        // Already registered and waiting, or already allowed: there is nothing to register, only to show.
        if [.notRegistered, .notFound].contains(daemon.status) { register() }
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
        dropConnection()
        try? await daemon.unregister()
        register()
        guard daemon.status == .enabled else { return false }
        return await handshake()
    }

    /// Two tries. A helper of another build exits when it hears ours, and an idle helper may have been
    /// exiting just as the message arrived. Either way launchd starts the one in this bundle for the second try.
    private func handshake() async -> Bool {
        for _ in 0..<2 {
            let theirs: String? = await call(timeout: Self.handshakeTimeout) { [build] helper, reply in helper.handshake(build: build, reply: reply) }
            if theirs == build { return true }
            dropConnection()
            try? await Task.sleep(for: .milliseconds(500))
        }
        return false
    }

    private func register() {
        do {
            try daemon.register()
        } catch {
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

/// Resumes a continuation exactly once, whichever of reply, error and timeout arrives first.
private nonisolated final class SingleAnswer<Value: Sendable>: Sendable {
    private enum State { case empty, waiting(CheckedContinuation<Value?, Never>), early(Value?), done }
    private let state = Mutex(State.empty)

    func wait(with continuation: CheckedContinuation<Value?, Never>) {
        let early: Value?? = state.withLock { state in
            if case .early(let value) = state {
                state = .done
                return .some(value)
            }
            state = .waiting(continuation)
            return nil
        }
        if let early { continuation.resume(returning: early) }
    }

    func resume(_ value: Value?) {
        let waiting: CheckedContinuation<Value?, Never>? = state.withLock { state in
            switch state {
            case .waiting(let continuation):
                state = .done
                return continuation
            case .empty:
                state = .early(value)
                return nil
            case .early, .done:
                return nil
            }
        }
        waiting?.resume(returning: value)
    }
}
