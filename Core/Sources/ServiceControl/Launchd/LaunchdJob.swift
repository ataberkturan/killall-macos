import Foundation

/// Where launchd runs a job: once per logged-in user, or once for the whole Mac.
public enum JobDomain: String, Codable, Hashable, Sendable { case user, system }

/// Names a launchd job of macOS. This is the only thing the app ever sends the helper: the label of a `system` job.
public struct LaunchdJob: Codable, Hashable, Sendable {
    // MARK: - Properties
    public let label: String
    public let domain: JobDomain

    // MARK: - Initialization
    public init(label: String, domain: JobDomain) {
        self.label = label
        self.domain = domain
    }
}

/// Whether launchd starts a job again by itself after it exits, from the weakest promise to the strongest.
public enum Relaunch: Comparable, Sendable {
    /// Only when something needs it.
    case onDemand
    /// After a signal, a crash or an exit with an error. After an exit with 0 it is like `onDemand`.
    case unlessCleanExit
    case always
}

/// What this Mac's launchd property list says about a job.
public struct JobDefinition: Equatable, Sendable {
    // MARK: - Properties
    public let job: LaunchdJob
    /// Full path of the executable, symlinks resolved, so that it equals what the kernel reports for a process.
    public let program: String
    public let relaunch: Relaunch

    public var processName: String { (program as NSString).lastPathComponent }

    // MARK: - Initialization
    public init(job: LaunchdJob, program: String, relaunch: Relaunch) {
        self.job = job
        self.program = program
        self.relaunch = relaunch
    }
}
