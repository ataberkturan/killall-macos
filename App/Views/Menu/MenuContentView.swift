import AppKit
import RestartCore

/// Everything between the search field and the standard items at the bottom of the menu.
final class MenuContentView: NSView {
    // MARK: - Properties
    static let width: CGFloat = 400
    private static let inset: CGFloat = 8

    var onPoint: (Int) -> Void = { _ in }
    var onClick: (MenuChoice) -> Void = { _ in }
    var onPress: (MenuChoice) -> Void = { _ in }

    private var choiceViews: [ChoiceView] = []
    private var nextY: CGFloat = 0
    override var isFlipped: Bool { true }

    // MARK: - Initialization
    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: Self.width, height: 10))
        setAccessibilityElement(true)
        setAccessibilityRole(.list)
        setAccessibilityLabel(String(localized: "Services"))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: - Methods
    /// Draws the whole screen again. The menu resizes with this view's frame.
    func show(_ state: MenuState, store: RestartStore) {
        subviews.forEach { $0.removeFromSuperview() }
        choiceViews = []
        nextY = 0

        if case .home = state.screen { addHeader(String(localized: "Favorites")) }
        if state.choices.isEmpty { addNoResults() }

        var tileIndex = 0
        var isShowingOthers = false
        for (index, choice) in state.choices.enumerated() {
            let view: ChoiceView
            switch choice {
            case .service(let service):
                if service.category == nil, !isShowingOthers {
                    isShowingOthers = true
                    addHeader(String(localized: "Other Services"))
                }
                view = ServiceRow(.init(service, state: store.rowState(of: service)))
                place(view, height: ServiceRow.height)
            case .category(let category):
                if tileIndex == 0 { addHeader(String(localized: "Categories")) }
                view = CategoryTile(category.style)
                placeTile(view, at: tileIndex)
                tileIndex += 1
            case .restartAll(let category):
                addSeparator()
                view = ServiceRow(.init(restartAll: store.restartAllTargets(in: category).count))
                place(view, height: ServiceRow.height)
            case .back:
                guard case .category(let category) = state.screen else { continue }
                view = BackHeader(title: category.style.fullName)
                place(view, height: BackHeader.height)
            }
            view.onPoint = { [weak self] in self?.onPoint(index) }
            view.onClick = { [weak self] in self?.onClick(choice) }
            view.onPress = { [weak self] in self?.onPress(choice) }
            choiceViews.append(view)
        }
        setFrameSize(NSSize(width: Self.width, height: nextY + 4))
        select(state.selection)
    }

    func select(_ index: Int?) {
        for (position, view) in choiceViews.enumerated() { view.isSelected = position == index }
        setAccessibilitySelectedChildren(choiceViews.filter(\.isSelected))
    }

    /// The keyboard stays in the search field, so VoiceOver has to be told what is selected in the list.
    func announceSelection(after introduction: String? = nil) {
        NSAccessibility.post(element: self, notification: .selectedChildrenChanged)
        let view = choiceViews.first(where: \.isSelected)
        let parts = [introduction, view?.accessibilityLabel(), view?.accessibilityHelp()].compactMap(\.self)
        if !parts.isEmpty { announce(parts.joined(separator: ", ")) }
    }

    // MARK: - Layout
    private var contentWidth: CGFloat { Self.width - 2 * Self.inset }

    private func place(_ view: NSView, height: CGFloat) {
        view.frame = NSRect(x: Self.inset, y: nextY, width: contentWidth, height: height)
        addSubview(view)
        nextY += height
    }

    private func placeTile(_ view: NSView, at index: Int) {
        let gap: CGFloat = 8, columns = CGFloat(MenuState.tileColumns)
        let side: CGFloat = 4
        let width = (contentWidth - 2 * side - gap * (columns - 1)) / columns
        let column = CGFloat(index % MenuState.tileColumns)
        if index > 0, column == 0 { nextY += CategoryTile.height + gap }
        view.frame = NSRect(x: Self.inset + side + column * (width + gap), y: nextY, width: width, height: CategoryTile.height)
        addSubview(view)
        if index == ServiceCategory.allCases.count - 1 { nextY += CategoryTile.height }
    }

    private func addHeader(_ title: String) {
        let label = NSTextField.menuLabel(title, size: 12, weight: .semibold, color: .menuSecondaryText)
        label.setAccessibilityElement(true)
        label.frame = NSRect(x: Self.inset + 10, y: nextY + 9, width: contentWidth - 20, height: 16)
        addSubview(label)
        nextY += 29
    }

    private func addSeparator() {
        let line = NSBox(frame: NSRect(x: Self.inset + 10, y: nextY + 5, width: contentWidth - 20, height: 1))
        line.boxType = .separator
        addSubview(line)
        nextY += 11
    }

    private func addNoResults() {
        let label = NSTextField.menuLabel(String(localized: "No Results"), size: 13, color: .menuSecondaryText)
        label.alignment = .center
        label.setAccessibilityElement(true)
        label.frame = NSRect(x: Self.inset, y: nextY + 24, width: contentWidth, height: 18)
        addSubview(label)
        nextY += 64
    }
}
