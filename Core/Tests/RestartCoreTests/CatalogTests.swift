import ServiceControl
import Testing
@testable import RestartCore

struct CatalogTests {
    let catalog: Catalog
    init() throws { catalog = try Catalog.bundled() }

    @Test func hasEveryDocumentedService() {
        #expect(catalog.services.count == 83)
        #expect(Set(catalog.services.map(\.id)).count == 83)
        #expect(ServiceCategory.allCases.count == 16)
        #expect(ServiceCategory.allCases.allSatisfy { !catalog.services(in: $0).isEmpty })
    }

    @Test func everyServiceHasTexts() {
        for service in catalog.services {
            #expect((3...6).contains(service.summary.split(separator: " ").count), "\(service.id)")
            #expect(!service.problems.isEmpty, "\(service.id)")
            #expect((service.risk == .disruptive) == (service.interruption != nil), "\(service.id)")
        }
    }

    @Test func lockedServicesAreNotInCatalog() {
        for id in ["WindowServer", "loginwindow", "launchd", "watchdogd", "logd", "opendirectoryd", "securityd"] {
            #expect(catalog.service(id: id) == nil)
            #expect(LockedServices.reason(forProcessNamed: id) != nil)
        }
        for service in catalog.services {
            #expect(LockedServices.reason(forProcessNamed: service.id) == nil, "\(service.id)")
            #expect(service.risk != .locked)
        }
        #expect(LockedServices.reason(forProcessNamed: "WindowServer") == .endsSession)
        #expect(LockedServices.reason(forProcessNamed: "securityd") == .unsafe)
    }

    @Test func everyServiceNamesItsLaunchdJobs() throws {
        for service in catalog.services {
            #expect(!service.jobs.isEmpty, "\(service.id)")
            #expect(service.jobs.allSatisfy { LaunchdJobIndex.isValidLabel($0.label) }, "\(service.id)")
            #expect(Set(service.jobs).count == service.jobs.count, "\(service.id)")
        }
        #expect(try #require(catalog.service(id: "Dock")).jobs == [LaunchdJob(label: "com.apple.Dock.agent", domain: .user)])
        #expect(try #require(catalog.service(id: "coreaudiod")).jobs == [LaunchdJob(label: "com.apple.audio.coreaudiod", domain: .system)])
        #expect(try #require(catalog.service(id: "cfprefsd")).jobs.map(\.domain) == [.user, .system])
        #expect(try #require(catalog.service(id: "softwareupdated")).jobs.count == 2)
        // The PRD lists these under User although a daemon with the same executable exists.
        for id in ["cloudd", "akd", "rapportd", "iconservicesagent", "nsurlsessiond"] {
            #expect(try #require(catalog.service(id: id)).jobs.map(\.domain) == [.user], "\(id)")
        }
    }

    /// The helper compiles its list in and can't read the catalog. `Scripts/make-catalog.py` writes both.
    @Test func helperAllowsExactlyTheCatalogsSystemJobs() {
        let system = catalog.services.flatMap(\.jobs).filter { $0.domain == .system }.map(\.label)
        #expect(AllowedSystemJobs.labels == Set(system))
        #expect(system.count == 28)
    }

    @Test func commonServicesExist() {
        #expect(Catalog.common.compactMap(catalog.service(id:)).count == 4)
    }
}
