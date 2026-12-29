import AppKit
import RestartCore

/// The keyboard stays in the search field while the menu is open, so the field's delegate also moves the selection.
extension StatusItemController: NSSearchFieldDelegate {
    // MARK: - Properties
    private var isOnTile: Bool {
        guard let selection = menuState.selection, case .category = menuState.choices[selection] else { return false }
        return true
    }

    // MARK: - Methods
    func controlTextDidChange(_ notification: Notification) {
        menuState.setQuery(searchRow.field.stringValue)
        showContent()
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveUp): move(.up)
        case #selector(NSResponder.moveDown): move(.down)
        case #selector(NSResponder.moveLeft) where isOnTile: move(.left)
        case #selector(NSResponder.moveRight) where isOnTile: move(.right)
        case #selector(NSResponder.insertNewline):
            if let selection = menuState.selection { activate(menuState.choices[selection]) }
        case #selector(NSResponder.cancelOperation):
            if menuState.escape() { menu.cancelTracking() } else {
                searchRow.field.stringValue = ""
                showContent()
            }
        default: return false
        }
        return true
    }

    private func move(_ direction: MenuMove) {
        menuState.move(direction)
        content.select(menuState.selection)
        content.announceSelection()
    }
}
