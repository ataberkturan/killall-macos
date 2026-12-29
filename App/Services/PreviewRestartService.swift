import Foundation
import RestartCore

/// Stand-in for the restart backend, so that every designed state can be seen.
///
/// NOTHING HERE TOUCHES A REAL SERVICE. Availability, search and results are invented. Only `AppDelegate`
/// names this type, so the real service replaces it in one line.
nonisolated struct PreviewRestartService: RestartService {
    // MARK: - Properties
    let catalog: Catalog

    private static let others = [
        Service.other(id: "WindowManagerHelper", risk: .safe), .other(id: "WindowServer", risk: .locked),
        .other(id: "syncdefaultsd", risk: .safe), .other(id: "loginwindow", risk: .locked),
        .other(id: "securityd", risk: .locked),
    ]

    // MARK: - Methods
    func availability() -> [String: Availability] {
        var result = Dictionary(uniqueKeysWithValues: (catalog.services + Self.others).map { ($0.id, Availability.ready) })
        result["mediaremoteagent"] = .notRunning
        result["Siri"] = .notRunning
        result["liveactivitiesd"] = .missing
        result["mds"] = .needsHelper
        result["hidd"] = .needsHelper
        return result
    }

    /// Plain word matching: every word has to start some word of the service's texts.
    func search(_ query: String) -> [Service] {
        let query = Self.fold(query)
        let words = query.split(separator: " ")
        let matches = catalog.services.filter { service in
            let text = Self.fold(([service.name, service.id, service.summary] + service.problems).joined(separator: " "))
                .split { !$0.isLetter && !$0.isNumber }
            return words.allSatisfy { word in text.contains { $0.hasPrefix(word) } }
        }
        let ranked = matches.filter { Self.isStrong($0, query) } + matches.filter { !Self.isStrong($0, query) }
        return Array(ranked.prefix(8)) + Self.others.filter { Self.fold($0.id).contains(query) }.prefix(5)
    }

    func restart(_ service: Service) async -> RestartOutcome {
        try? await Task.sleep(for: .seconds(1.2))
        return switch service.id {
        case "fontd": .failed(.didNotStop)
        case "WallpaperAgent", "MenuBarAgent": .failed(.didNotReturn)
        case "quicklookd", "assistantd": .startsWhenNeeded
        default: .restarted
        }
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
            .replacing("’", with: "").replacing("'", with: "")
    }

    private static func isStrong(_ service: Service, _ query: String) -> Bool {
        fold(service.name).hasPrefix(query) || service.problems.contains { fold($0) == query }
    }
}
