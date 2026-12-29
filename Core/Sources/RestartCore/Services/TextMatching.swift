import Foundation

/// Turns what people type, and the catalog's texts, into comparable words.
public enum TextMatching {
    // MARK: - Properties
    /// Words that carry no meaning in a problem description. "not", "no" and "won't" are kept: they carry it.
    static let fillers: Set<String> = [
        "my", "the", "a", "an", "is", "are", "i", "it", "to", "in", "on", "of", "and", "for", "me", "im", "its",
        "does", "do", "has", "have", "when", "with", "am", "be", "been",
    ]
    private static let locale = Locale(identifier: "en_US")

    // MARK: - Methods
    /// Lowercased, without diacritics or apostrophes, and with "wi-fi" as one word.
    public static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: locale)
            .replacing("’", with: "").replacing("'", with: "").replacing("wi-fi", with: "wifi")
    }

    /// Folded words, in order. Anything that isn't a letter or a digit separates words.
    public static func words(_ text: String) -> [String] {
        fold(text).split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    /// "connecting", "connected" and "connects" all become "connect".
    public static func stem(_ word: String) -> String {
        guard !word.hasSuffix("ss") else { return word }
        for suffix in ["ing", "ed", "es", "s"] where word.hasSuffix(suffix) && word.count - suffix.count >= 3 {
            return String(word.dropLast(suffix.count))
        }
        return word
    }

    /// The stems a query is matched by. Filler words are dropped unless nothing else was typed.
    public static func queryStems(_ text: String) -> [String] {
        let all = words(text)
        let meaningful = all.filter { !fillers.contains($0) }
        return (meaningful.isEmpty ? all : meaningful).map(stem)
    }

    /// How well a typed stem matches a catalog stem: 1 equal, 0.85 prefix, 0.7 one typo, 0 otherwise.
    /// A typo never changes the first letter: without that rule "sound" finds "no networks found".
    public static func quality(of typed: String, against word: String) -> Double {
        if typed == word { return 1 }
        if typed.count >= 2, word.hasPrefix(typed) { return 0.85 }
        if typed.count >= 4, word.count >= 4, typed.first == word.first, isOneEditApart(Array(typed.unicodeScalars), Array(word.unicodeScalars)) { return 0.7 }
        return 0
    }

    /// One inserted, deleted or replaced character, or two neighbours swapped.
    static func isOneEditApart(_ a: [Unicode.Scalar], _ b: [Unicode.Scalar]) -> Bool {
        guard abs(a.count - b.count) <= 1 else { return false }
        var start = 0
        while start < a.count, start < b.count, a[start] == b[start] { start += 1 }
        var endA = a.count, endB = b.count
        while endA > start, endB > start, a[endA - 1] == b[endB - 1] { endA -= 1; endB -= 1 }
        let restA = endA - start, restB = endB - start
        if restA + restB == 1 || (restA == 1 && restB == 1) { return true }
        return restA == 2 && restB == 2 && a[start] == b[start + 1] && a[start + 1] == b[start]
    }
}
