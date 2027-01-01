import Foundation
import Testing
@testable import ServiceControl

struct LaunchdJobIndexTests {
    private func plist(_ values: [String: Any]) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0)
    }

    @Test func readsProgramOrFirstArgument() throws {
        let program = try plist(["Label": "com.apple.a", "Program": "/usr/libexec/a"])
        let arguments = try plist(["Label": "com.apple.b", "ProgramArguments": ["/usr/sbin/b", "-x"]])
        #expect(LaunchdJobIndex.definition(from: program, domain: .system)?.program == "/usr/libexec/a")
        #expect(LaunchdJobIndex.definition(from: arguments, domain: .user)?.job == LaunchdJob(label: "com.apple.b", domain: .user))
    }

    /// No label, no program, another vendor's label, an interpreter, a tool, outside the system, a relative path.
    @Test(arguments: [
        ["Program": "/usr/libexec/a"],
        ["Label": "com.apple.a"],
        ["Label": "org.cups.cupsd", "Program": "/usr/sbin/cupsd"],
        ["Label": "com.apple.a", "Program": "/bin/bash"],
        ["Label": "com.apple.a", "Program": "/usr/bin/true"],
        ["Label": "com.apple.a", "Program": "/usr/local/libexec/a"],
        ["Label": "com.apple.a", "Program": "relative/a"],
    ])
    func skipsWhatCantBeRestartedSafely(_ values: [String: String]) throws {
        #expect(try LaunchdJobIndex.definition(from: plist(values), domain: .system) == nil)
    }

    @Test func unreadableDataIsSkipped() {
        #expect(LaunchdJobIndex.definition(from: Data("<?xml nonsense".utf8), domain: .system) == nil)
    }

    @Test func keepAliveDecidesRelaunch() {
        #expect(LaunchdJobIndex.relaunch(true) == .always)
        #expect(LaunchdJobIndex.relaunch(false) == .onDemand)
        #expect(LaunchdJobIndex.relaunch(nil) == .onDemand)
        #expect(LaunchdJobIndex.relaunch(["SuccessfulExit": false]) == .unlessCleanExit)
        #expect(LaunchdJobIndex.relaunch(["SuccessfulExit": false, "AfterInitialDemand": true]) == .unlessCleanExit)
        #expect(LaunchdJobIndex.relaunch(["Crashed": true]) == .onDemand)
        #expect(LaunchdJobIndex.relaunch(["SuccessfulExit": false, "PathState": ["/x": true]]) == .onDemand)
    }

    @Test func readsADirectoryAndResolvesSymlinks() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        // /usr/libexec exists on every Mac; the file itself doesn't need to.
        try plist(["Label": "com.apple.a", "Program": "/usr/libexec/./a"]).write(to: directory.appending(path: "a.plist"))
        try plist(["Label": "com.apple.a", "Program": "/usr/libexec/duplicate"]).write(to: directory.appending(path: "b.plist"))
        try Data("junk".utf8).write(to: directory.appending(path: "c.plist"))
        let index = LaunchdJobIndex(directories: [(directory.path, .system)])
        #expect(index.definitions.count == 2)
        #expect(index.definition(for: LaunchdJob(label: "com.apple.a", domain: .system))?.program == "/usr/libexec/a")
        #expect(index.definition(for: LaunchdJob(label: "com.apple.a", domain: .user)) == nil)
        #expect(LaunchdJobIndex(directories: [(directory.path, .system)], domains: [.user]).definitions.isEmpty)
    }

    /// Reads this Mac's real property lists. On macOS 27.0.1 this found 882 jobs in about 50 ms.
    @Test func readsThisMac() throws {
        let index = LaunchdJobIndex()
        #expect(index.definitions.count > 500)
        let dock = try #require(index.definition(for: LaunchdJob(label: "com.apple.Dock.agent", domain: .user)))
        #expect(dock.program == "/System/Library/CoreServices/Dock.app/Contents/MacOS/Dock")
        #expect(dock.relaunch == .unlessCleanExit)
        #expect(index.definition(for: LaunchdJob(label: "com.apple.imagent", domain: .user))?.relaunch == .unlessCleanExit)
        #expect(index.definition(for: LaunchdJob(label: "com.apple.notificationcenterui.agent", domain: .user))?.relaunch == .always)
        #expect(index.definition(for: LaunchdJob(label: "com.apple.audio.coreaudiod", domain: .system))?.relaunch == .onDemand)
        // No job may point at an interpreter or a tool.
        #expect(!index.definitions.contains { $0.program.hasPrefix("/bin/") || $0.program.hasPrefix("/usr/bin/") })
        #expect(index.definitions.allSatisfy { LaunchdJobIndex.isValidLabel($0.job.label) })
    }
}
