import Darwin
import Testing
@testable import ServiceControl

struct LockedServicesTests {
    @Test func namesTheReason() {
        #expect(LockedServices.reason(forProcessNamed: "WindowServer") == .endsSession)
        #expect(LockedServices.reason(forProcessNamed: "loginwindow") == .endsSession)
        for name in ["launchd", "watchdogd", "logd", "opendirectoryd", "securityd", "runningboardd", "tccd", "smd"] {
            #expect(LockedServices.reason(forProcessNamed: name) == .unsafe, "\(name)")
        }
        #expect(LockedServices.reason(forProcessNamed: "Dock") == nil)
        #expect(LockedServices.reason(forProcessNamed: "windowserver") == nil)
    }

    /// Losing one of these can detach a mounted disk, cut off a firmware update or break code signing for every app.
    @Test(arguments: ["diskimagesiod", "fskitd", "storagekitd", "hdiejectd", "accessoryupdaterd", "uarpd", "taskgated",
                      "containermanagerd_system", "applekeystored", "seputil", "suhelperd",
                      "userfsd", "corestoragehelperd", "retimerd", "installcoordinationd", "systemmigrationd", "mobile_obliterator", "taskgated-helper"])
    func whatHoldsDisksFirmwareAndKeysIsLocked(_ name: String) {
        #expect(LockedServices.reason(forProcessNamed: name) == .unsafe)
    }

    /// Reads one real process: launchd is Apple's code. Nothing is signalled.
    @Test func appleCodeIsRecognized() throws {
        let launchd = try #require(SystemProcessLookup().process(pid: 1))
        #expect(isAppleCode(launchd))
        let nobody = RunningProcess(identity: ProcessIdentity(pid: 99_999_999, startTime: 1), path: "/usr/libexec/x", uid: 0, parent: 1)
        #expect(!isAppleCode(nobody))
    }
}
