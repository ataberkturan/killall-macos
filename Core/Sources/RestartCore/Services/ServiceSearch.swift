import Foundation

/// Finds catalog services by name, process name or a described problem.
public struct ServiceSearch: Sendable {
    // MARK: - Properties
    public static let catalogLimit = 8
    public static let otherLimit = 5
    static let queryLimit = 100

    private struct Entry: Sendable {
        let service: Service
        let name: String          // folded words joined by spaces
        let id: String
        let problems: [String]    // folded, as written
        let nameStems, summaryStems, allStems: [String]
        let problemStems: [[String]]
    }

    private let entries: [Entry]
    private let documentFrequency: [String: Int]

    // MARK: - Initialization
    public init(_ services: [Service]) {
        entries = services.map { service in
            let name = TextMatching.words(service.name), id = TextMatching.words(service.id)
            let nameStems = (name + id).map(TextMatching.stem)
            let summary = TextMatching.words(service.summary).map(TextMatching.stem)
            let problems = service.problems.map { TextMatching.words($0).map(TextMatching.stem) }
            return Entry(service: service, name: name.joined(separator: " "), id: id.joined(separator: " "),
                         problems: service.problems.map { TextMatching.words($0).joined(separator: " ") },
                         nameStems: nameStems, summaryStems: summary, allStems: nameStems + summary + problems.flatMap(\.self),
                         problemStems: problems)
        }
        documentFrequency = entries.reduce(into: [:]) { counts, entry in
            for stem in Set(entry.allStems) { counts[stem, default: 0] += 1 }
        }
    }

    // MARK: - Methods
    /// At most `catalogLimit` services, best first.
    public func results(for text: String) -> [Service] {
        let text = String(text.prefix(Self.queryLimit))
        let query = TextMatching.words(text).joined(separator: " ")
        let stems = TextMatching.queryStems(text)
        guard !stems.isEmpty else { return [] }
        let weights = stems.map { log(Double(entries.count + 1) / Double(documentFrequency[$0] ?? 2)) + 0.1 }
        let total = weights.reduce(0, +)

        func coverage(_ words: [String]) -> Double {
            guard !words.isEmpty else { return 0 }
            var matched = 0.0
            for (stem, weight) in zip(stems, weights) {
                matched += weight * (words.map { TextMatching.quality(of: stem, against: $0) }.max() ?? 0)
            }
            return matched / total
        }

        var ranked: [(tier: Int, score: Double, index: Int)] = []
        for (index, entry) in entries.enumerated() {
            let tier = if entry.name == query || entry.id == query { 0 }
                else if entry.name.hasPrefix(query) { 1 }
                else if entry.name.contains(query) || entry.id.hasPrefix(query) { 2 }
                else { 3 }
            let all = coverage(entry.allStems)
            guard tier < 3 || all >= 0.45 else { continue }
            var score = all + (entry.problemStems.map(coverage).max() ?? 0) + 0.6 * coverage(entry.nameStems) + 0.3 * coverage(entry.summaryStems)
            if entry.problems.contains(query) { score += 2.5 }
            ranked.append((tier, score, index))
        }
        // Weak matches would bury the likely cause. Name matches always stay.
        let best = ranked.filter { $0.tier == 3 }.map(\.score).max() ?? 0
        ranked.removeAll { $0.tier == 3 && $0.score < 0.4 * best }
        ranked.sort { ($0.tier, -$0.score, $0.index) < ($1.tier, -$1.score, $1.index) }
        return ranked.prefix(Self.catalogLimit).map { entries[$0.index].service }
    }

    /// Services outside the catalog are known only by process name: prefix matches first, then the rest, by name.
    public static func others(_ services: [Service], matching text: String) -> [Service] {
        let query = TextMatching.fold(String(text.prefix(queryLimit))).filter { !$0.isWhitespace }
        guard query.count >= 2 else { return [] }
        let matches = services.map { (service: $0, name: TextMatching.fold($0.name)) }.filter { $0.name.contains(query) }
        return matches.sorted { ($0.name.hasPrefix(query) ? 0 : 1, $0.name) < ($1.name.hasPrefix(query) ? 0 : 1, $1.name) }
            .prefix(otherLimit).map(\.service)
    }
}
