import Foundation

/// The launchd jobs macOS itself defines, read from the property lists Apple ships.
///
/// Both the app and the helper build it from the same directories. They are on the sealed system volume or
/// protected by System Integrity Protection, so nothing a client says can change what a label resolves to.
public struct LaunchdJobIndex: Sendable {
    // MARK: - Properties
    public static let systemDirectories: [(path: String, domain: JobDomain)] = [
        ("/System/Library/LaunchAgents", .user), ("/System/Library/LaunchDaemons", .system),
        ("/Library/Apple/System/Library/LaunchAgents", .user), ("/Library/Apple/System/Library/LaunchDaemons", .system),
    ]
    /// Executables outside these directories are tools and interpreters such as `/bin/bash`. Matching a
    /// process by such a path would hit processes that have nothing to do with the job.
    /// `usbmuxd` really lives under `/Library/Apple`: its framework in `/System` is a symlink. XProtect and MRT are
    /// in `/Library/Apple/System/Library/CoreServices` and stay out.
    static let programPrefixes = ["/System/Library/", "/usr/libexec/", "/usr/sbin/", "/Library/Apple/System/Library/PrivateFrameworks/"]
    static let labelPrefix = "com.apple."
    static let maximumLabelLength = 128

    public let definitions: [JobDefinition]
    private let byJob: [LaunchdJob: JobDefinition]

    // MARK: - Initialization
    public init(definitions: [JobDefinition]) {
        self.definitions = definitions
        // Two property lists can carry one label (com.apple.sysdiagnose does). The first one wins.
        byJob = Dictionary(definitions.map { ($0.job, $0) }) { first, _ in first }
    }

    /// Reads every property list in the directories. Unreadable files and jobs that aren't restartable are skipped.
    public init(directories: [(path: String, domain: JobDomain)] = LaunchdJobIndex.systemDirectories, domains: Set<JobDomain> = [.user, .system]) {
        var found: [JobDefinition] = []
        for directory in directories where domains.contains(directory.domain) {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
            for name in names.sorted() where name.hasSuffix(".plist") {
                guard let data = FileManager.default.contents(atPath: directory.path + "/" + name),
                      let definition = Self.definition(from: data, domain: directory.domain) else { continue }
                found.append(definition)
            }
        }
        self.init(definitions: found)
    }

    // MARK: - Methods
    public func definition(for job: LaunchdJob) -> JobDefinition? { byJob[job] }

    /// A label is all the helper accepts, so it is checked before it is looked up.
    public static func isValidLabel(_ label: String) -> Bool {
        label.hasPrefix(labelPrefix) && label.utf8.count <= maximumLabelLength && label.utf8.allSatisfy { byte in
            (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(byte) || (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(byte)
                || (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte) || [UInt8(ascii: "."), UInt8(ascii: "-"), UInt8(ascii: "_")].contains(byte)
        }
    }

    static func definition(from data: Data, domain: JobDomain) -> JobDefinition? {
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let label = plist["Label"] as? String, isValidLabel(label),
              let program = plist["Program"] as? String ?? (plist["ProgramArguments"] as? [String])?.first,
              program.hasPrefix("/") else { return nil }
        // The kernel reports a process's path with symlinks resolved; 73 of the 910 jobs on macOS 27.0.1 name a symlink.
        let resolved = URL(fileURLWithPath: program).resolvingSymlinksInPath().path
        guard programPrefixes.contains(where: resolved.hasPrefix) else { return nil }
        return JobDefinition(job: LaunchdJob(label: label, domain: domain), program: resolved, relaunch: relaunch(plist["KeepAlive"]))
    }

    /// `always` when the job is meant to be running all the time: `KeepAlive` is true, or its only condition is
    /// `SuccessfulExit` false. With the latter launchd brings the job back after a signal or a crash, but not if it
    /// handles `SIGTERM` and exits with 0. Dock and Finder are such jobs, so one that stays away must be reported,
    /// not passed off as "Starts When Needed". Everything else comes back when something needs it.
    static func relaunch(_ keepAlive: Any?) -> Relaunch {
        if let always = keepAlive as? Bool { return always ? .always : .onDemand }
        guard let conditions = keepAlive as? [String: Any], conditions["SuccessfulExit"] as? Bool == false,
              Set(conditions.keys).isSubset(of: ["SuccessfulExit", "AfterInitialDemand"]) else { return .onDemand }
        return .always
    }
}
