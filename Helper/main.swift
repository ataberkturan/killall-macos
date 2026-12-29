import Foundation
import OSLog
import ServiceControl

/// The privileged helper: a launch daemon that stops macOS system services for the app.
///
/// launchd starts it when the app connects and it exits when it has been idle, so it is not a process that
/// sits around as root. Everything it decides is in `HelperRequestHandler`, which is unit tested.
private let log = Logger(subsystem: HelperConstants.helperIdentifier, category: "helper")
#if DEBUG
private let allowsDevelopmentSigning = true
#else
private let allowsDevelopmentSigning = false
#endif

/// The build this helper was compiled into, from the Info.plist embedded in the executable.
private let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"

final class HelperService: NSObject, HelperProtocol, NSXPCListenerDelegate, Sendable {
    private let handler = HelperRequestHandler(stopper: ServiceStopper(lookup: SystemProcessLookup(), signals: SystemSignalSender(),
                                                                       isTrusted: isAppleCode))
    private let idle = IdleExit()

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        // The listener has already rejected every peer that doesn't satisfy the code signing requirement.
        connection.exportedInterface = NSXPCInterface(with: HelperProtocol.self)
        connection.exportedObject = self
        connection.activate()
        idle.touch()
        return true
    }

    func exitWhenUnused() { idle.touch() }

    func handshake(build theirs: String, reply: @escaping @Sendable (String) -> Void) {
        reply(build)
        // A newer app is talking to an older helper that launchd still has running. Make room for the new one.
        if theirs != build { idle.exitWhenIdle(after: .milliseconds(200)) } else { idle.touch() }
    }

    func stopService(label: String, reply: @escaping @Sendable (Int) -> Void) {
        idle.begin()
        Task {
            let result = await handler.stop(label: label)
            log.notice("stop \(label, privacy: .public): \(String(describing: result), privacy: .public)")
            reply(result.rawValue)
            idle.end()
        }
    }
}

/// Exits the process once nothing has been asked of it for a while. launchd starts it again on demand.
final class IdleExit: Sendable {
    private struct State { var working = 0; var generation = 0 }
    private let state = OSAllocatedUnfairLock(initialState: State())
    private static let timeout: DispatchTimeInterval = .seconds(10)

    func begin() { state.withLock { $0.working += 1; $0.generation += 1 } }
    func end() { state.withLock { $0.working -= 1 }; touch() }
    func touch() { exitWhenIdle(after: Self.timeout) }

    func exitWhenIdle(after delay: DispatchTimeInterval) {
        let generation = state.withLock { $0.generation += 1; return $0.generation }
        DispatchQueue.global().asyncAfter(deadline: .now() + delay) { [state] in
            let isIdle = state.withLock { $0.working == 0 && $0.generation == generation }
            if isIdle { exit(EXIT_SUCCESS) }
        }
    }
}

// Only launchd starts it, as root. Run by hand, it does nothing.
guard getuid() == 0 else {
    log.error("Not running as root. Exiting.")
    exit(EXIT_FAILURE)
}
let service = HelperService()
let listener = NSXPCListener(machServiceName: HelperConstants.helperIdentifier)
listener.setConnectionCodeSigningRequirement(HelperConstants.clientRequirement(allowsDevelopmentSigning: allowsDevelopmentSigning))
listener.delegate = service
listener.activate()
// A rejected peer starts the helper but never reaches the delegate, so the clock starts here.
service.exitWhenUnused()
log.notice("Helper build \(build, privacy: .public) is listening.")
dispatchMain()
