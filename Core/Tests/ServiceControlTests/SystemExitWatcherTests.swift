import Darwin
import Foundation
import Testing
@testable import ServiceControl

/// The kernel's side, with children of this test that end by themselves. Nothing is signalled.
struct SystemExitWatcherTests {
    @Test(arguments: [(0, Int32(0)), (1, 256)])
    func reportsHowAProcessEnded(code: Int, expected: Int32) async throws {
        let process = Process(), input = Pipe()
        process.executableURL = URL(filePath: "/bin/sh")
        // Waits for the pipe to close, so that it can't end before it is watched.
        process.arguments = ["-c", "read line; exit \(code)"]
        process.standardInput = input
        try process.run()
        let status = SystemExitWatcher().watch(pid: process.processIdentifier)
        #expect(status() == nil)
        try input.fileHandleForWriting.close()
        let poll = Poll { try? await Task.sleep(for: $0) }
        #expect(await poll.wait(for: .seconds(5)) { status() != nil })
        #expect(status() == expected)
        // The answer stays.
        #expect(status() == expected)
    }

    /// launchd runs as root, and the kernel tells only those who could signal a process how it ended.
    @Test func aProcessThatCantBeWatchedHasNoStatus() {
        #expect(SystemExitWatcher().watch(pid: 1)() == nil)
    }
}
