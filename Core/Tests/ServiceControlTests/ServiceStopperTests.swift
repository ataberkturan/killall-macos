import Darwin
import Testing
import TestSupport
@testable import ServiceControl

/// Every test runs against `FakeSystem`. No signal leaves the test process.
struct ServiceStopperTests {
    let system = FakeSystem()
    let dock = "/System/Library/CoreServices/Dock.app/Contents/MacOS/Dock"
    var mine: ServiceTarget { ServiceTarget(path: dock, owner: .user(501)) }

    @Test func termIsEnough() async {
        system.add(dock, pid: 10)
        #expect(await ServiceStopper(system).stop(mine) == .stopped)
        #expect(system.signals.map(\.signal) == [SIGTERM])
        #expect(system.now == 0)
    }

    @Test func stubbornProcessIsKilledAfterThreeSeconds() async {
        system.add(dock, pid: 10, .init(exitsAfterTerm: nil))
        #expect(await ServiceStopper(system).stop(mine) == .stopped)
        #expect(system.signals.map(\.signal) == [SIGTERM, SIGKILL])
        #expect(system.now == 3)
    }

    @Test func slowExitIsWaitedFor() async {
        system.add(dock, pid: 10, .init(exitsAfterTerm: 2.5))
        #expect(await ServiceStopper(system).stop(mine) == .stopped)
        #expect(system.signals.map(\.signal) == [SIGTERM])
    }

    @Test func unkillableProcessFails() async {
        system.add(dock, pid: 10, .init(exitsAfterTerm: nil, exitsAfterKill: nil))
        #expect(await ServiceStopper(system).stop(mine) == .didNotStop)
        #expect(system.now == 5)
    }

    @Test func refusedSignalIsDenied() async {
        system.add(dock, pid: 10, .init(signalError: EPERM))
        #expect(await ServiceStopper(system).stop(mine) == .denied)
        #expect(system.signals.count == 1)
    }

    @Test func nothingRunningSendsNothing() async {
        #expect(await ServiceStopper(system).stop(mine) == .notRunning)
        #expect(system.signals.isEmpty)
    }

    /// The PID now belongs to another process: same number, different start time.
    @Test func reusedPIDIsNeverSignalled() async {
        let original = system.add(dock, pid: 10)
        let lookup = StaleLookup(listed: [original], system: system)
        let stranger = RunningProcess(identity: ProcessIdentity(pid: 10, startTime: 99), path: "/bin/zsh", uid: 501, parent: 1)
        system.replace(pid: 10, with: stranger)
        let stopper = ServiceStopper(lookup: lookup, signals: system, isTrusted: { _ in true }) { system.sleep($0) }
        #expect(await stopper.stop(mine) == .stopped)
        #expect(system.signals.isEmpty)
    }

    /// Same PID and path, later start time: launchd already replaced the instance that was listed.
    @Test func sameServiceRestartedOnTheSamePIDIsNotSignalled() async {
        let original = system.add(dock, pid: 10)
        let lookup = StaleLookup(listed: [original], system: system)
        system.replace(pid: 10, with: RunningProcess(identity: ProcessIdentity(pid: 10, startTime: 99), path: dock, uid: 501, parent: 1))
        let stopper = ServiceStopper(lookup: lookup, signals: system, isTrusted: { _ in true }) { system.sleep($0) }
        #expect(await stopper.stop(mine) == .stopped)
        #expect(system.signals.isEmpty)
    }

    /// One instance ignores SIGTERM. The other has already been replaced when the timeout ends, and its successor
    /// must not get the SIGKILL.
    @Test func newInstanceIsNotKilled() async {
        system.add(dock, pid: 10)
        system.add(dock, pid: 11, .init(returnsAfter: 0.1))
        system.script(pid: 10, .init(exitsAfterTerm: nil))
        #expect(await ServiceStopper(system).stop(mine) == .stopped)
        #expect(system.signals.map(\.pid) == [10, 11, 10])
        #expect(system.signals.map(\.signal) == [SIGTERM, SIGTERM, SIGKILL])
        #expect(system.all().map(\.pid) == [5001])
    }

    /// Cancelling ends every wait at once. That is not the timeout, so it must not lead to a SIGKILL.
    @Test func cancellationNeverKills() async {
        system.add(dock, pid: 10, .init(exitsAfterTerm: nil))
        let stopper = ServiceStopper(lookup: system, signals: system, isTrusted: { _ in true }) { [system] in
            withUnsafeCurrentTask { $0?.cancel() }
            system.sleep($0)
        }
        let target = mine
        #expect(await Task { await stopper.stop(target) }.value == .didNotStop)
        #expect(system.signals.map(\.signal) == [SIGTERM])
    }

    @Test func everyInstanceOfThisUserIsSignalledAndNobodyElses() async {
        system.add(dock, pid: 10)
        system.add(dock, pid: 11)
        system.add(dock, pid: 12, uid: 502)
        system.add(dock, pid: 13, uid: 0)
        #expect(await ServiceStopper(system).stop(mine) == .stopped)
        #expect(Set(system.signals.map(\.pid)) == [10, 11])
    }

    @Test func systemTargetTakesSystemAccountsOnly() async {
        let audio = "/usr/sbin/coreaudiod"
        system.add(audio, pid: 20, uid: 202)
        system.add(audio, pid: 21, uid: 0)
        system.add(audio, pid: 22, uid: 501)
        #expect(await ServiceStopper(system).stop(ServiceTarget(path: audio, owner: .system)) == .stopped)
        #expect(Set(system.signals.map(\.pid)) == [20, 21])
    }

    @Test func simulatorCopiesAreLeftAlone() async {
        system.add("/Library/Developer/CoreSimulator/Volumes/iOS/RuntimeRoot" + dock, pid: 10)
        system.add(dock, pid: 11, parent: 4242)
        #expect(await ServiceStopper(system).stop(mine) == .notRunning)
        #expect(system.signals.isEmpty)
    }

    @Test func zombieCountsAsStopped() async {
        system.add(dock, pid: 10, zombie: true)
        #expect(await ServiceStopper(system).stop(mine) == .notRunning)
    }

    @Test func untrustedProcessIsRefusedWithoutASignal() async {
        system.add(dock, pid: 10)
        #expect(await ServiceStopper(system, isTrusted: { _ in false }).stop(mine) == .denied)
        #expect(system.signals.isEmpty)
    }
}

/// Lists what it was given, but answers single lookups from the live table: the gap in which a PID is reused.
private struct StaleLookup: ProcessLookup {
    let listed: [RunningProcess]
    let system: FakeSystem
    func all() -> [RunningProcess] { listed }
    func process(pid: pid_t) -> RunningProcess? { system.process(pid: pid) }
}
