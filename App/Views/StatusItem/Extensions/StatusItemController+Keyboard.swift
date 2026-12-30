import AppKit
import RestartCore

/// The keyboard belongs to the search field while the menu is open. These keys move the selection instead,
/// except on the standard items at the bottom, where the menu handles them itself.
extension StatusItemController {
    // MARK: - Properties
    private var isOnTile: Bool {
        guard let selection = menuState.selection, case .category = menuState.choices[selection] else { return false }
        return true
    }

    // MARK: - Methods
    /// Returns true when the key was used and the menu must not see it.
    func handleKey(_ event: NSEvent) -> Bool {
        let isOnStandardItem = menu.highlightedItem.map { $0.view == nil } ?? false
        guard !isOnStandardItem, !isGoingToStandardItems else { return false }
        let editor = searchRow.field.currentEditor() as? NSTextView
        let isPlain = event.modifierFlags.isDisjoint(with: [.command, .option, .control])
        // An input method needs these keys for its own candidates.
        guard isPlain, editor?.hasMarkedText() != true else { return editText(event, in: editor) }

        switch event.specialKey {
        case .upArrow: move(.up)
        case .downArrow: goDown(.down)
        case .leftArrow where isOnTile: move(.left)
        case .rightArrow where isOnTile: move(.right)
        case .backTab: move(.previous)
        case .tab where event.modifierFlags.contains(.shift): move(.previous)
        case .tab: goDown(.next)
        case .carriageReturn, .enter:
            if let selection = menuState.selection { activate(menuState.choices[selection]) }
        case _ where event.charactersIgnoringModifiers == "\u{1b}": goBack()
        default: return editText(event, in: editor)
        }
        return true
    }

    /// The menu takes the keyboard whenever it highlights something, even when the pointer only crosses a row.
    func keepKeyboardInSearch(whileHighlighting item: NSMenuItem?) {
        if let item, item.view == nil {
            isGoingToStandardItems = false
            content.select(nil)
        } else if isGoingToStandardItems {
            if item != nil { pressDownInMenu() }
        } else {
            content.select(menuState.selection)
            searchRow.takeKeyboard()
        }
    }

    /// Keys the menu would use for its own navigation go straight to the text, and so do the shortcuts of an Edit menu.
    /// It leaves other keys alone.
    private func editText(_ event: NSEvent, in editor: NSTextView?) -> Bool {
        if editor?.performEditShortcut(event) == true { return true }
        let isMenuKey = [.leftArrow, .rightArrow, .upArrow, .downArrow, .tab, .carriageReturn, .enter].contains(event.specialKey)
            || [" ", "\u{1b}"].contains(event.charactersIgnoringModifiers)
        guard isMenuKey, let editor else { return false }
        editor.keyDown(with: event)
        return true
    }

    private func goBack() {
        if menuState.escape() { return menu.cancelTracking() }
        searchAnnouncement?.cancel()
        searchRow.field.stringValue = ""
        showContent()
        announceHome()
    }

    @discardableResult
    private func move(_ direction: MenuMove) -> Bool {
        guard menuState.move(direction) else { return false }
        content.select(menuState.selection)
        content.announceSelection()
        return true
    }

    // MARK: - Standard items
    /// Moves down, or on to Open at Login, About and Quit after the last choice.
    ///
    /// AppKit can't highlight an item from code. The menu goes from the search row to the content to the first
    /// standard item with its own Down key, so it gets as many of those as it needs.
    private func goDown(_ direction: MenuMove) {
        if move(direction) { return }
        content.select(nil)
        isGoingToStandardItems = true
        pressDownInMenu()
    }

    private func pressDownInMenu() {
        guard let window = searchRow.window, let arrow = UnicodeScalar(NSDownArrowFunctionKey).map(String.init),
              let event = NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [.numericPad, .function],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                characters: arrow, charactersIgnoringModifiers: arrow, isARepeat: false, keyCode: 125) else { return }
        NSApp.postEvent(event, atStart: true)
    }
}
