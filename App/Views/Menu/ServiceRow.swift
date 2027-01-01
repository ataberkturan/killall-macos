import AppKit
import RestartCore

/// A large row: icon, name, one line below it, and sometimes a label or symbol at the end.
final class ServiceRow: ChoiceView {
    // MARK: - Properties
    static let height: CGFloat = 50

    struct Content {
        var name: String
        var subtitle: String
        var symbol: String
        var color: NSColor
        var symbolColor: NSColor = .white
        var trailingText: String?
        var trailingSymbol: String?
        var isDimmed = false
        var isEnabled = true
        var tooltip: String?
    }

    private let content: Content
    private let name: NSTextField
    private let subtitle: NSTextField
    private let trailingLabel: NSTextField
    private let trailingImage = NSImageView()
    private let icon: IconView
    override var cornerRadius: CGFloat { 12 }
    override var fillColor: NSColor? { isSelected ? .selectedContentBackgroundColor : nil }

    // MARK: - Initialization
    init(_ content: Content) {
        self.content = content
        name = .menuLabel(content.name, size: 14, weight: .semibold)
        subtitle = .menuLabel(content.subtitle, size: 12)
        trailingLabel = .menuLabel(content.trailingText ?? "", size: 12)
        icon = IconView(symbol: content.symbol, color: content.color, symbolColor: content.symbolColor, size: 32)
        let help = [content.subtitle, content.trailingText].compactMap(\.self).joined(separator: ", ")
        super.init(isEnabled: content.isEnabled, label: content.name, help: help)
        toolTip = content.tooltip
        icon.alphaValue = content.isDimmed ? 0.45 : 1
        trailingImage.symbolConfiguration = .init(pointSize: 13, weight: .medium)
        trailingImage.setAccessibilityElement(false)
        [icon, name, subtitle, trailingLabel, trailingImage].forEach(addSubview)
        updateColors()
    }

    // MARK: - Methods
    override func selectionChanged() {
        super.selectionChanged()
        updateColors()
        needsLayout = true
    }

    private func updateColors() {
        let selected = NSColor.alternateSelectedControlTextColor
        name.textColor = isSelected ? selected : content.isDimmed ? .disabledControlTextColor : .labelColor
        subtitle.textColor = isSelected ? selected : .menuSecondaryText
        trailingLabel.textColor = subtitle.textColor
        trailingImage.contentTintColor = subtitle.textColor
        // Only a row that can restart something offers the restart symbol.
        let offersRestart = isSelected && isChoiceEnabled && content.trailingText == nil
        let symbol = content.trailingSymbol ?? (offersRestart ? "arrow.clockwise" : nil)
        trailingImage.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
    }

    override func layout() {
        super.layout()
        icon.setFrameOrigin(NSPoint(x: 8, y: (bounds.height - 32) / 2))
        var end = bounds.width - 14
        if trailingImage.image != nil {
            trailingImage.frame = NSRect(x: end - 20, y: (bounds.height - 20) / 2, width: 20, height: 20)
            end -= 28
        }
        if content.trailingText != nil {
            let size = trailingLabel.fittingSize
            trailingLabel.frame = NSRect(x: end - size.width, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
            end -= size.width + 8
        }
        let start: CGFloat = 52
        let nameHeight = name.fittingSize.height, subtitleHeight = subtitle.fittingSize.height
        let top = (bounds.height - nameHeight - subtitleHeight - 1) / 2
        name.frame = NSRect(x: start, y: top, width: end - start, height: nameHeight)
        subtitle.frame = NSRect(x: start, y: top + nameHeight + 1, width: end - start, height: subtitleHeight)
    }
}

// MARK: - ServiceRow.Content Extension
extension ServiceRow.Content {
    // MARK: - Initialization
    init(_ service: Service, state: RowState) {
        let style = service.category?.style ?? .other
        name = service.name
        subtitle = service.category == nil ? String(localized: "Background macOS service") : service.summary
        symbol = style.symbol
        color = style.color
        symbolColor = style.symbolColor
        tooltip = service.id
        switch state {
        case .ready:
            break
        case .restarting:
            trailingText = String(localized: "Restarting…")
            isDimmed = true
        case .notRunning:
            trailingText = String(localized: "Not Running")
            subtitle = service.startHint ?? subtitle
            isDimmed = true
        case .needsHelper:
            subtitle = String(localized: "Needs one-time approval")
            trailingSymbol = "lock.fill"
        case .missing:
            subtitle = String(localized: "Not available on this Mac")
            isDimmed = true
        case .locked:
            subtitle = service.endsSession
                ? String(localized: "Can’t be restarted: ends your session")
                : String(localized: "Can’t be restarted safely")
            trailingSymbol = "lock.fill"
            isDimmed = true
        }
        isEnabled = state == .ready || state == .needsHelper
    }

    init(restartAll count: Int) {
        name = String(localized: "Restart All")
        subtitle = switch count {
        case 0: String(localized: "No safe services to restart")
        case 1: String(localized: "Restarts 1 safe service in this category")
        default: String(localized: "Restarts \(count) safe services in this category")
        }
        symbol = "arrow.clockwise"
        color = .systemGray
        isDimmed = count == 0
        isEnabled = count > 0
    }
}
