import AppKit

/// Lets the open menu's content see key presses and clicks before the menu does.
///
/// While a menu is open it takes the arrow keys, Tab, Return and Esc for itself, even when a text field
/// inside it has the keyboard. Those keys never reach the field, and event monitors don't run during menu tracking.
/// Clicks on the standard items never reach a view of ours either.
final class MenuApplication: NSApplication {
    // MARK: - Properties
    /// Gets every key press and left click, and returns true when the menu must not see it. Set only while the menu is open.
    var onMenuEvent: ((NSEvent) -> Bool)?

    // MARK: - Methods
    override func nextEvent(matching mask: NSEvent.EventTypeMask, until expiration: Date?, inMode mode: RunLoop.Mode, dequeue: Bool) -> NSEvent? {
        while true {
            let event = super.nextEvent(matching: mask, until: expiration, inMode: mode, dequeue: dequeue)
            guard let event, dequeue, [.keyDown, .leftMouseDown, .leftMouseUp].contains(event.type),
                  onMenuEvent?(event) == true else { return event }
        }
    }
}
