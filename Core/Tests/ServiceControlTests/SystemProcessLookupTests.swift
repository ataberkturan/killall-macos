import Darwin
import Testing
@testable import ServiceControl

/// Reads this Mac's real process table. It only reads.
struct SystemProcessLookupTests {
    let lookup = SystemProcessLookup()

    @Test func findsItself() throws {
        let own = try #require(lookup.process(pid: getpid()))
        #expect(own.uid == getuid())
        #expect(own.path.hasPrefix("/"))
        #expect(own.identity.startTime > 0)
        #expect(!own.isZombie)
        #expect(lookup.all().contains(own))
    }

    /// The app has to see root's processes to know that a system service is running.
    @Test func readsOtherUsersProcessesWithoutPrivileges() throws {
        let launchd = try #require(lookup.process(pid: 1))
        #expect(launchd.path == "/sbin/launchd")
        #expect(launchd.uid == 0)
        #expect(launchd.identity.startTime > 0)
        #expect(lookup.all().filter { $0.uid < 500 && $0.parent == 1 }.count > 50)
    }

    /// The table and a single lookup ask the kernel in different ways, and a signal is only sent when both agree.
    @Test func tableAgreesWithSingleLookups() {
        let before = lookup.all().compactMap { lookup.process(pid: $0.pid) }
        let table = Set(lookup.all())
        // Only processes that stayed the same all along can be compared.
        let unchanged = before.filter { lookup.process(pid: $0.pid) == $0 }
        #expect(unchanged.count > 50)
        #expect(unchanged.filter { !table.contains($0) }.isEmpty)
    }

    @Test func missingProcessIsNil() {
        #expect(lookup.process(pid: 99_999_999) == nil)
    }

    @Test func identityIsStableAcrossLookups() throws {
        #expect(try #require(lookup.process(pid: 1)).identity == lookup.process(pid: 1)?.identity)
    }
}
