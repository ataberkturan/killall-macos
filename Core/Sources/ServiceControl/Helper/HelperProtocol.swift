import Foundation

/// Everything the helper can be asked. There is no PID, path, signal or command in it, and there never will be.
@objc public protocol HelperProtocol {
    /// Replies with the helper's build. A helper that hears a different build from the app exits after its
    /// work is done, so that launchd starts the one in the current app bundle.
    func handshake(build: String, reply: @escaping @Sendable (String) -> Void)
    /// Stops the processes of one of the system launchd jobs in `AllowedSystemJobs`. Replies with a `HelperReply` raw value.
    func stopService(label: String, reply: @escaping @Sendable (Int) -> Void)
}

public enum HelperReply: Int, Equatable, Sendable {
    case stopped, notRunning, didNotStop, denied
    /// On the locked list.
    case locked
    /// Not a system job Apple ships on this Mac.
    case unknownService
    /// Not a well-formed label.
    case invalidRequest
    /// The same executable is already being stopped, or too many requests are in flight.
    case busy
    /// A well-formed label that is not in `AllowedSystemJobs`.
    case notAllowed
}
