import AppKit

// MARK: - NSTextView Extension
extension NSTextView {
    // MARK: - Methods
    /// ⌘A, ⌘C, ⌘V and ⌘X. An Edit menu normally answers these, and a menu bar app has none.
    /// Returns true when the key was one of them.
    func performEditShortcut(_ event: NSEvent) -> Bool {
        // Caps Lock doesn't count as a modifier here.
        guard event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command else { return false }
        // With Command held, `characters` is the Latin letter on every keyboard layout.
        switch event.characters?.lowercased() {
        case "a": selectAll(nil)
        case "c": copy(nil)
        case "v": paste(nil)
        case "x": cut(nil)
        default: return false
        }
        return true
    }
}
