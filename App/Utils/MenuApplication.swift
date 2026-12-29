import AppKit

/// Lets the open menu's content see key presses before the menu does.
///
/// While a menu is open it takes the arrow keys, Tab, Return and Esc for itself, even when a text field
/// inside it has the keyboard. Those keys never reach the field, and event monitors don't run during menu tracking.
final class MenuApplication: NSApplication {
    // MARK: - Properties
    /// Returns true when it used the key. Set only while the menu is open.
    var onMenuKeyDown: ((NSEvent) -> Bool)?

    // MARK: - Methods
    override func nextEvent(matching mask: NSEvent.EventTypeMask, until expiration: Date?, inMode mode: RunLoop.Mode, dequeue: Bool) -> NSEvent? {
        while true {
            let event = super.nextEvent(matching: mask, until: expiration, inMode: mode, dequeue: dequeue)
            guard let event, dequeue, event.type == .keyDown, onMenuKeyDown?(event) == true else { return event }
        }
    }
}
