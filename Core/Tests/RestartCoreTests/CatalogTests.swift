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
        }
    }

    @Test func favoritesExist() {
        #expect(Catalog.favorites.compactMap(catalog.service(id:)).count == 4)
    }
}
