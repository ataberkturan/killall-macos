import Darwin
import Foundation
import ServiceControl
import Testing
@testable import RestartCore

/// Reads this Mac's real launchd property lists and process table. It only reads: nothing is signalled.
/// A failure after a macOS update means the catalog needs `Scripts/make-catalog.py` run again.
struct ThisMacTests {
    static let index = LaunchdJobIndex()
    /// Catalog services that this macOS version doesn't have. The menu shows them as "Not available on this Mac".
    static var absent: Set<String> {
        if #available(macOS 27, *) { [] } else { ["MenuBarAgent"] }
    }

    @Test func everyCatalogJobExistsOnThisMac() throws {
        let catalog = try Catalog.bundled()
        for service in catalog.services where !Self.absent.contains(service.id) {
            #expect(!service.jobs.isEmpty, "\(service.id)")
            for job in service.jobs {
                let definition = Self.index.definition(for: job)
                #expect(definition?.processName == service.id, "\(service.id): \(job.label)")
                #expect(definition.map { FileManager.default.fileExists(atPath: $0.program) } == true, "\(service.id)")
            }
        }
    }

    @Test func lockedProcessesAreKnownToTheIndex() {
        let names = Set(Self.index.definitions.map(\.processName))
        #expect(names.contains("WindowServer"))
        #expect(names.contains("loginwindow"))
    }

    @Test func scanFindsWhatRunsHere() async throws {
        let catalog = try Catalog.bundled()
        let lookup = SystemProcessLookup()
        // The stopper is never used: this test only scans.
        let stopper = ServiceStopper(lookup: lookup, signals: NoSignals(), isTrusted: { _ in false })
        let backend = SystemRestartService(catalog: catalog, lookup: lookup, exits: SystemExitWatcher(), stopper: stopper, helper: NoHelper(), user: getuid(), index: { Self.index })
        let snapshot = await backend.scan()
        #expect(snapshot.availability["Dock"] == .ready)
        #expect(snapshot.availability["coreaudiod"] == .needsHelper)
        #expect(Set(snapshot.availability.filter { $0.value == .missing }.keys) == Self.absent)
        // Roughly 200 running services outside the catalog on macOS 27.0.1.
        #expect(snapshot.availability.count > catalog.services.count + 50)
        #expect(backend.search("WindowServer").first?.risk == .locked)
        #expect(backend.search("loginwindow").first?.risk == .locked)
    }
}

private struct NoSignals: SignalSender {
    func send(_ signal: Int32, to pid: pid_t) -> Int32 { EPERM }
}

private struct NoHelper: PrivilegedHelper {
    func status() async -> HelperStatus { .notRegistered }
    func register() async {}
    func renewRegistration() async {}
    func openSettings() async {}
    func stop(label: String) async -> HelperReply? { nil }
}
