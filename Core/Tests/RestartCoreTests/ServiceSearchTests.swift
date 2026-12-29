import Foundation
import Testing
@testable import RestartCore

struct ServiceSearchTests {
    let catalog: Catalog
    let search: ServiceSearch

    init() throws {
        catalog = try Catalog.bundled()
        search = ServiceSearch(catalog.services)
    }

    private func ids(_ query: String) -> [String] { search.results(for: query).map(\.id) }

    /// The PRD's definition of done: every phrase in SERVICES.md, every name and every process name.
    @Test func everyDocumentedPhraseIsInTheTopThree() {
        for service in catalog.services {
            for phrase in service.problems + [service.name, service.id] {
                #expect(ids(phrase).prefix(3).contains(service.id), "\(phrase) -> \(ids(phrase))")
            }
        }
    }

    @Test(arguments: [
        ("no sound", "coreaudiod"), ("my speakers are not working", "coreaudiod"), ("audio", "coreaudiod"),
        ("my notifcation wont close", "NotificationCenter"), ("notification won't close", "NotificationCenter"),
        ("airpods not connecting", "bluetoothd"), ("bluetoth", "bluetoothd"), ("blúetooth", "bluetoothd"),
        ("i cant copy and paste", "pboard"), ("wifi keeps disconnecting", "airportd"), ("Wi-Fi", "airportd"),
        ("internet is not working", "mDNSResponder"), ("COREAUDIOD", "coreaudiod"), ("ＤＯＣＫ", "Dock"),
        ("the dock is stuck", "Dock"), ("notif", "NotificationCenter"), ("airdrop", "sharingd"),
    ])
    func findsServiceFirst(query: String, id: String) {
        #expect(ids(query).first == id, "\(ids(query))")
    }

    /// Names that start with the query, then names that contain it, then problems and descriptions.
    @Test func nameMatchesComeBeforeProblemMatches() {
        #expect(ids("airplay").prefix(2) == ["AirPlayXPCHelper", "AirPlayUIAgent"])
        #expect(ids("sound").first == "systemsoundserverd")
        #expect(ids("sound").contains("coreaudiod"))
        #expect(Array(ids("bluetooth").prefix(3)) == ["bluetoothd", "bluetoothuserd", "BTLEServer"])
    }

    @Test func weakMatchesAreDropped() {
        #expect(!ids("no sound").contains("airportd"))
        #expect(!ids("no sound").contains("mDNSResponder"))
        // "sound" is one letter from "found", but a typo never changes the first letter.
        #expect(!ids("sound").contains("airportd"))
    }

    @Test func severalLikelyCausesAreAllShown() {
        #expect(Set(ids("fan loud")).isSuperset(of: ["photoanalysisd", "mediaanalysisd"]))
        #expect(Set(ids("dns not working").prefix(2)) == ["mDNSResponder", "mDNSResponderHelper"])
    }

    @Test(arguments: ["", "   ", "xyzzy", "🔇", "?!", "is the my"])
    func findsNothing(query: String) {
        #expect(ids(query).isEmpty)
    }

    @Test func neverMoreThanEight() {
        #expect(ids("a").count == ServiceSearch.catalogLimit)
        #expect(ids("not working").count <= ServiceSearch.catalogLimit)
    }

    @Test(.timeLimit(.minutes(1))) func longPasteIsCutShort() {
        let paste = String(repeating: "notification won't close ", count: 4000)
        let start = ContinuousClock.now
        #expect(ids(paste).first == "NotificationCenter")
        #expect(ContinuousClock.now - start < .milliseconds(100))
    }

    // MARK: - Other Services
    @Test func otherServicesMatchByProcessName() {
        let others = ["syncdefaultsd", "WindowServer", "WindowManagerHelper", "nsurlstoraged", "a", "b", "c", "d"].map { Service.other(id: $0, risk: .safe) }
        #expect(ServiceSearch.others(others, matching: "window").map(\.id) == ["WindowManagerHelper", "WindowServer"])
        #expect(ServiceSearch.others(others, matching: "SERVER").map(\.id) == ["WindowServer"])
        #expect(ServiceSearch.others(others, matching: "d").isEmpty)
        #expect(ServiceSearch.others(others, matching: "sync defaults").map(\.id) == ["syncdefaultsd"])
        #expect(ServiceSearch.others(others, matching: "defaults").map(\.id) == ["syncdefaultsd"])
        let many = (0..<20).map { Service.other(id: "helperd\($0)", risk: .safe) }
        #expect(ServiceSearch.others(many, matching: "helper").count == ServiceSearch.otherLimit)
    }
}

struct TextMatchingTests {
    @Test func foldsCaseDiacriticsApostrophesAndWiFi() {
        #expect(TextMatching.words("Won’t CLOSE, wi-fi café!") == ["wont", "close", "wifi", "cafe"])
    }

    @Test(arguments: [("connecting", "connect"), ("connected", "connect"), ("connects", "connect"), ("pages", "pag"),
                      ("wireless", "wireless"), ("is", "is"), ("keys", "key"), ("missing", "miss")])
    func stems(word: String, stem: String) {
        #expect(TextMatching.stem(word) == stem)
    }

    @Test func fillerWordsAreDroppedUnlessNothingElseWasTyped() {
        #expect(TextMatching.queryStems("my speakers are not working") == ["speaker", "not", "work"])
        #expect(TextMatching.queryStems("is the my") == ["is", "the", "my"])
    }

    @Test func matchQuality() {
        #expect(TextMatching.quality(of: "connect", against: "connect") == 1)
        #expect(TextMatching.quality(of: "notif", against: "notification") == 0.85)
        #expect(TextMatching.quality(of: "notifcation", against: "notification") == 0.7)
        #expect(TextMatching.quality(of: "bluetoth", against: "bluetooth") == 0.7)
        #expect(TextMatching.quality(of: "wfii", against: "wifi") == 0.7)
        #expect(TextMatching.quality(of: "sound", against: "found") == 0)
        #expect(TextMatching.quality(of: "cat", against: "car") == 0)
        #expect(TextMatching.quality(of: "n", against: "notification") == 0)
    }
}
