import Darwin
import Foundation
import Testing
import TestSupport
@testable import ServiceControl

struct HelperRequestHandlerTests {
    let system = FakeSystem()
    let audio = JobDefinition(job: LaunchdJob(label: "com.apple.audio.coreaudiod", domain: .system),
                              program: "/usr/sbin/coreaudiod", relaunch: .onDemand)
    let windowServer = JobDefinition(job: LaunchdJob(label: "com.apple.WindowServer", domain: .system),
                                     program: "/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/Resources/WindowServer",
                                     relaunch: .onDemand)
    let agent = JobDefinition(job: LaunchdJob(label: "com.apple.Dock.agent", domain: .user),
                              program: "/System/Library/CoreServices/Dock.app/Contents/MacOS/Dock", relaunch: .always)

    let display = JobDefinition(job: LaunchdJob(label: "com.apple.displaypolicyd", domain: .system),
                                program: "/usr/libexec/displaypolicyd", relaunch: .onDemand)

    /// The helper as it ships: only the catalog's labels.
    var handler: HelperRequestHandler { handler(allowing: AllowedSystemJobs.labels) }

    func handler(allowing allowed: Set<String>) -> HelperRequestHandler {
        let index = LaunchdJobIndex(definitions: [audio, windowServer, agent, display])
        return HelperRequestHandler(stopper: ServiceStopper(system), allowed: allowed) { index }
    }

    @Test func stopsAKnownDaemon() async {
        system.add(audio.program, pid: 20, uid: 202)
        #expect(await handler.stop(label: audio.job.label) == .stopped)
        #expect(system.signals.map(\.pid) == [20])
    }

    /// A process name, a path, a PID, a second command, a path traversal, a space, another vendor, too long, not ASCII.
    @Test(arguments: ["", "coreaudiod", "/usr/sbin/coreaudiod", "577", "com.apple.audio.coreaudiod; echo x", "com.apple.../../x",
                      "com.apple.a b", "com.example.daemon", "com.apple." + String(repeating: "a", count: 200), "com.apple.caf\u{e9}"])
    func malformedLabelIsRejected(_ label: String) async {
        system.add(audio.program, pid: 20, uid: 202)
        #expect(await handler.stop(label: label) == .invalidRequest)
        #expect(system.signals.isEmpty)
    }

    /// A real daemon of macOS, running, with a well-formed label. It is not in the catalog, so it is not stopped.
    @Test func daemonOutsideTheCatalogIsRefused() async {
        system.add(display.program, pid: 25, uid: 0)
        #expect(await handler.stop(label: display.job.label) == .notAllowed)
        #expect(await handler.stop(label: "com.apple.nosuchdaemon") == .notAllowed)
        #expect(system.signals.isEmpty)
    }

    /// The list is only labels. One that this Mac has no property list for still resolves to nothing.
    @Test func allowedLabelWithoutAJobIsUnknown() async {
        #expect(await handler(allowing: ["com.apple.nosuchdaemon"]).stop(label: "com.apple.nosuchdaemon") == .unknownService)
    }

    /// A user agent's label is not a system job, even though the app knows it and even if the list named it.
    @Test func agentLabelIsNotASystemJob() async {
        system.add(agent.program, pid: 30, uid: 501)
        #expect(await handler.stop(label: agent.job.label) == .notAllowed)
        #expect(await handler(allowing: [agent.job.label]).stop(label: agent.job.label) == .unknownService)
        #expect(system.signals.isEmpty)
    }

    /// The locked list holds even if a locked job's label were ever added to the allowed ones by mistake.
    @Test func lockedServiceIsRefused() async {
        system.add(windowServer.program, pid: 40, uid: 88)
        #expect(await handler.stop(label: windowServer.job.label) == .notAllowed)
        #expect(await handler(allowing: [windowServer.job.label]).stop(label: windowServer.job.label) == .locked)
        #expect(system.signals.isEmpty)
    }

    @Test func noAllowedLabelIsMalformed() {
        #expect(!AllowedSystemJobs.labels.isEmpty)
        #expect(AllowedSystemJobs.labels.allSatisfy(LaunchdJobIndex.isValidLabel))
    }

    @Test func aUsersCopyAtTheSamePathIsNotTouched() async {
        system.add(audio.program, pid: 21, uid: 501)
        #expect(await handler.stop(label: audio.job.label) == .notRunning)
        #expect(system.signals.isEmpty)
    }

    @Test func secondRequestForTheSameJobIsBusy() async {
        system.add(audio.program, pid: 20, uid: 202, .init(exitsAfterTerm: nil, exitsAfterKill: nil))
        let gate = Gate()
        // Another label with the same executable would stop the same processes, so it is the same request.
        let twin = JobDefinition(job: LaunchdJob(label: "com.apple.audio.twin", domain: .system), program: audio.program, relaunch: .onDemand)
        let index = LaunchdJobIndex(definitions: [audio, twin])
        let slow = ServiceStopper(lookup: system, signals: system, isTrusted: { _ in true }) { [system] duration in
            await gate.wait()
            system.sleep(duration)
        }
        let handler = HelperRequestHandler(stopper: slow, allowed: [audio.job.label, twin.job.label]) { index }
        async let first = handler.stop(label: audio.job.label)
        while await handler.isIdle { await Task.yield() }
        async let second = handler.stop(label: audio.job.label)
        async let third = handler.stop(label: twin.job.label)
        await letOthersRun()
        await gate.open()
        #expect(await [second, third] == [.busy, .busy])
        #expect(await first == .didNotStop)
        #expect(await handler.isIdle)
    }

    @Test func fifthRequestInFlightIsBusy() async {
        let jobs = (0..<5).map {
            JobDefinition(job: LaunchdJob(label: "com.apple.test\($0)", domain: .system), program: "/usr/libexec/test\($0)", relaunch: .onDemand)
        }
        for (number, job) in jobs.enumerated() { system.add(job.program, pid: 60 + pid_t(number), uid: 0, .init(exitsAfterTerm: 1)) }
        let gate = Gate(), index = LaunchdJobIndex(definitions: jobs)
        let slow = ServiceStopper(lookup: system, signals: system, isTrusted: { _ in true }) { [system] duration in
            await gate.wait()
            system.sleep(duration)
        }
        let handler = HelperRequestHandler(stopper: slow, allowed: Set(jobs.map(\.job.label))) { index }
        await withTaskGroup(of: HelperReply.self) { group in
            for job in jobs.prefix(4) { group.addTask { await handler.stop(label: job.job.label) } }
            while system.signals.count < 4 { await Task.yield() }
            // If the limit were gone, the fifth would wait at the gate too, so open it whatever the answer is.
            async let fifth = handler.stop(label: jobs[4].job.label)
            await letOthersRun()
            await gate.open()
            #expect(await fifth == .busy)
            for await reply in group { #expect(reply == .stopped) }
        }
        #expect(!system.signals.map(\.pid).contains(64))
    }
}

/// Long enough for a request to be refused or to reach the gate.
private func letOthersRun() async { try? await Task.sleep(for: .milliseconds(100)) }

/// Holds the first request in its wait until the test has sent the second one.
private actor Gate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if !isOpen { await withCheckedContinuation { waiters.append($0) } }
    }

    func open() {
        isOpen = true
        waiters.forEach { $0.resume() }
        waiters = []
    }
}
