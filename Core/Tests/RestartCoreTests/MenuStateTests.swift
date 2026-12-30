import Testing
@testable import RestartCore

struct MenuStateTests {
    let catalog: Catalog
    var menu: MenuState

    init() throws {
        catalog = try Catalog.bundled()
        let audio = ["coreaudiod", "systemsoundserverd"].compactMap(catalog.service(id:))
        menu = MenuState(catalog: catalog) { $0 == "no sound" ? audio : [] }
    }

    private func service(_ id: String) throws -> Service { try #require(catalog.service(id: id)) }

    @Test func homeShowsCommonServicesThenCategories() {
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

    /// The menu's standard items come after the last choice, so the caller has to know when to go on to them.
    @Test mutating func movingDownPastTheLastChoiceIsReported() {
        menu.setQuery("no sound")
        #expect(menu.move(.down) == true)
        #expect(menu.move(.down) == false)
        #expect(menu.move(.next) == false)
        #expect(menu.selection == 1)
        menu.reset()
        menu.select(17)
        #expect(menu.move(.down) == false)
        menu.setQuery("xyzzy")
        #expect(menu.move(.down) == false)
    }

    @Test mutating func tabVisitsEveryChoiceInOrder() {
        for expected in 0..<20 {
            #expect(menu.move(.next) == true)
            #expect(menu.selection == expected)
        }
        #expect(menu.move(.previous) == true)
        #expect(menu.selection == 18)
    }

    @Test mutating func resetStartsOver() {
        menu.setQuery("no sound")
        menu.reset()
        #expect(menu.screen == .home)
        #expect(menu.selection == nil)
    }
}
