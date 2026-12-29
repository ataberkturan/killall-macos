import Testing
@testable import RestartCore

struct MenuModelTests {
    let catalog: Catalog
    var menu: MenuModel

    init() throws {
        catalog = try Catalog.bundled()
        let audio = ["coreaudiod", "systemsoundserverd"].compactMap(catalog.service(id:))
        menu = MenuModel(catalog: catalog) { $0 == "no sound" ? audio : [] }
        menu.availability = Dictionary(uniqueKeysWithValues: catalog.services.map { ($0.id, .ready) })
    }

    private func service(_ id: String) throws -> Service { try #require(catalog.service(id: id)) }

    @Test func homeShowsFavoritesThenCategories() {
        #expect(menu.screen == .home)
        #expect(menu.choices.count == 20)
        #expect(menu.choices.prefix(4).allSatisfy { if case .service = $0 { true } else { false } })
        #expect(menu.choices[4] == .category(ServiceCategory.allCases[0]))
        #expect(menu.selection == nil)
    }

    @Test mutating func typingShowsResultsAndSelectsFirst() throws {
        menu.setQuery("no sound")
        #expect(menu.screen == .results("no sound"))
        #expect(menu.selection == 0)
        #expect(try menu.choices[0] == .service(service("coreaudiod")))
    }

    @Test mutating func blankQueryReturnsHome() {
        menu.setQuery("no sound")
        menu.setQuery("   ")
        #expect(menu.screen == .home)
    }

    @Test mutating func noResultsHasNoSelection() {
        menu.setQuery("xyzzy")
        #expect(menu.choices.isEmpty)
        #expect(menu.selection == nil)
        menu.move(.down)
        #expect(menu.selection == nil)
    }

    @Test mutating func openingCategoryListsItsServices() {
        menu.open(.audio)
        #expect(menu.screen == .category(.audio))
        #expect(menu.choices.first == .back)
        #expect(menu.choices.dropFirst().dropLast() == catalog.services(in: .audio).map(MenuChoice.service)[...])
        #expect(menu.choices.last == .restartAll(.audio))
        #expect(menu.selection == 1)
    }

    @Test mutating func backReturnsHome() {
        menu.open(.audio)
        #expect(menu.isEnabled(.back))
        menu.goBack()
        #expect(menu.screen == .home)
    }

    @Test mutating func escapeClearsQueryThenCloses() {
        menu.setQuery("no sound")
        #expect(menu.escape() == false)
        #expect(menu.screen == .home)
        #expect(menu.escape() == true)
    }

    @Test mutating func escapeLeavesCategory() {
        menu.open(.audio)
        #expect(menu.escape() == false)
        #expect(menu.screen == .home)
    }

    @Test mutating func arrowsMoveByRowInTiles() {
        menu.select(4)
        menu.move(.down)
        #expect(menu.selection == 8)
        menu.move(.right)
        #expect(menu.selection == 9)
        menu.move(.up)
        #expect(menu.selection == 5)
        menu.move(.up)
        #expect(menu.selection == 3)
    }

    @Test mutating func arrowsStopAtTheEnds() {
        menu.move(.down)
        #expect(menu.selection == 0)
        menu.move(.up)
        #expect(menu.selection == 0)
        menu.move(.left)
        #expect(menu.selection == 0)
        menu.select(19)
        menu.move(.down)
        menu.move(.right)
        #expect(menu.selection == 19)
    }

    @Test mutating func disabledServicesCanBeSelectedButNotActivated() throws {
        let dock = try service("Dock")
        for value in [Availability.notRunning, .missing] {
            menu.availability["Dock"] = value
            #expect(!menu.isEnabled(.service(dock)))
        }
        menu.select(3)
        #expect(menu.selection == 3)
    }

    @Test mutating func rowStateFollowsPrecedence() throws {
        let dock = try service("Dock")
        #expect(menu.rowState(of: dock) == .ready)
        menu.restarting = ["Dock"]
        #expect(menu.rowState(of: dock) == .restarting)
        #expect(!menu.isEnabled(.service(dock)))
        menu.availability["Dock"] = .notRunning
        #expect(menu.rowState(of: dock) == .restarting)
        menu.availability["Dock"] = .missing
        #expect(menu.rowState(of: dock) == .missing)
        menu.restarting = []
        menu.availability["Dock"] = nil
        #expect(menu.rowState(of: dock) == .notRunning)
    }

    /// Choosing it leads to the one-time approval, so it has to be activatable.
    @Test mutating func serviceThatNeedsApprovalCanBeChosenButIsNotInRestartAll() throws {
        let dock = try service("Dock")
        menu.availability["Dock"] = .needsHelper
        #expect(menu.rowState(of: dock) == .needsHelper)
        #expect(menu.isEnabled(.service(dock)))
        #expect(!menu.restartAllTargets(in: .interface).contains(dock))
    }

    @Test func lockedServiceIsNeverEnabled() {
        let locked = Service.other(id: "WindowServer", risk: .locked)
        #expect(locked.category == nil)
        #expect(menu.rowState(of: locked) == .locked)
        #expect(!menu.isEnabled(.service(locked)))
    }

    @Test func restartAllCoversOnlyReadySafeServices() {
        let targets = menu.restartAllTargets(in: .interface).map(\.id)
        #expect(targets.contains("Dock"))
        #expect(!targets.contains("Finder"))
    }

    @Test mutating func restartAllIsDisabledWithoutTargets() {
        menu.availability = [:]
        #expect(!menu.isEnabled(.restartAll(.interface)))
    }

    @Test mutating func resetStartsOver() {
        menu.setQuery("no sound")
        menu.reset()
        #expect(menu.screen == .home)
        #expect(menu.selection == nil)
    }
}
