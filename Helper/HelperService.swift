import Foundation
import OSLog
import ServiceControl

/// Answers the app over XPC. It is transport only: what may be stopped is decided in `HelperRequestHandler`.
final class HelperService: NSObject, HelperProtocol, NSXPCListenerDelegate, Sendable {
    // MARK: - Properties
    let log = Logger(subsystem: HelperConstants.helperIdentifier, category: "helper")
    /// The build this helper was compiled into, from the Info.plist embedded in the executable.
    let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
    private let handler = HelperRequestHandler(stopper: ServiceStopper(lookup: SystemProcessLookup(), signals: SystemSignalSender(),
                                                                       isTrusted: isAppleCode))
    private let idle = IdleExit()

    // MARK: - NSXPCListenerDelegate
    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        // The listener has already rejected every peer that doesn't satisfy the code signing requirement.
        connection.exportedInterface = NSXPCInterface(with: HelperProtocol.self)
        connection.exportedObject = self
        connection.activate()
        idle.touch()
        return true
    }

    // MARK: - Methods
    /// Starts the idle clock before anyone has connected.
    func exitWhenUnused() { idle.touch() }

    // MARK: - HelperProtocol
    func handshake(build theirs: String, reply: @escaping @Sendable (String) -> Void) {
        reply(build)
        // A newer app is talking to an older helper that launchd still has running. Make room for the new one.
        if theirs != build { idle.exitWhenIdle(after: .milliseconds(200)) } else { idle.touch() }
    }

    func stopService(label: String, reply: @escaping @Sendable (Int) -> Void) {
        idle.begin()
        Task { [log] in
            let result = await handler.stop(label: label)
            // Only a label the handler looked up is written out. Anything else is the client's text, of any length.
            let name = [.invalidRequest, .notAllowed].contains(result) ? "a refused label" : label
            log.notice("stop \(name, privacy: .public): \(String(describing: result), privacy: .public)")
            reply(result.rawValue)
            idle.end()
        }
    }
}
