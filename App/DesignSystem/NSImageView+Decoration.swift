import AppKit

// MARK: - NSImageView Extension
extension NSImageView {
    // MARK: - Methods
    /// A picture that says nothing the text beside it doesn't. VoiceOver skips it.
    ///
    /// The cell is what assistive technologies see, and it names a symbol by itself: "mute" for `speaker.slash`.
    static func decoration(_ image: NSImage?) -> NSImageView {
        let view = NSImageView()
        view.image = image
        view.setAccessibilityElement(false)
        view.cell?.setAccessibilityElement(false)
        return view
    }
}
