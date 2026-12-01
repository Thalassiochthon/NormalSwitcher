import AppKit

enum CaretPanelTheme: String, CaseIterable {
    case system, graphite, paper

    var title: String {
        switch self {
        case .system: taskText("System", "Системная")
        case .graphite: taskText("Graphite", "Графит")
        case .paper: taskText("Paper", "Бумага")
        }
    }

    var restingOpacity: CGFloat { self == .system ? 0.68 : 0.94 }
}

private final class CaretControlButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class CaretBadgeView: NSVisualEffectView {
    let label = NSTextField(labelWithString: "")
    let correctionButton: NSButton = CaretControlButton(frame: .zero)
    let translationButton: NSButton = CaretControlButton(frame: .zero)
    let assistantButton: NSButton = CaretControlButton(frame: .zero)
    private let fill = NSView()
    private(set) var theme: CaretPanelTheme = .system

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        material = .popover
        state = .active
        blendingMode = .behindWindow
        layer?.masksToBounds = true
        fill.wantsLayer = true
        fill.frame = bounds
        fill.autoresizingMask = [.width, .height]
        addSubview(fill)

        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.alignment = .center
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        correctionButton.image = NSImage(systemSymbolName: "arrow.clockwise", accessibilityDescription: nil)
        correctionButton.isBordered = false
        correctionButton.isHidden = true
        correctionButton.widthAnchor.constraint(equalToConstant: 21).isActive = true
        translationButton.title = "文A"
        translationButton.font = .systemFont(ofSize: 10, weight: .semibold)
        translationButton.isBordered = false
        translationButton.isHidden = true
        translationButton.widthAnchor.constraint(equalToConstant: 25).isActive = true
        assistantButton.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: nil)
        assistantButton.controlSize = .small
        assistantButton.isBordered = false
        assistantButton.widthAnchor.constraint(equalToConstant: 19).isActive = true
        assistantButton.isHidden = true
        let row = NSStackView(views: [label, correctionButton, translationButton, assistantButton])
        row.orientation = .horizontal
        row.spacing = 2
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.centerXAnchor.constraint(equalTo: centerXAnchor),
            row.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -8),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        apply(.system)
    }

    required init?(coder: NSCoder) { nil }

    func apply(_ value: CaretPanelTheme) {
        theme = value
        switch value {
        case .system:
            appearance = nil
            fill.layer?.backgroundColor = nil
            layer?.cornerRadius = 5
            layer?.borderWidth = 0
        case .graphite:
            appearance = NSAppearance(named: .darkAqua)
            fill.layer?.backgroundColor = NSColor(srgbRed: 0.16, green: 0.17, blue: 0.19, alpha: 1).cgColor
            layer?.cornerRadius = 10
            layer?.borderColor = NSColor(white: 1, alpha: 0.26).cgColor
            layer?.borderWidth = 1
        case .paper:
            appearance = NSAppearance(named: .aqua)
            fill.layer?.backgroundColor = NSColor(srgbRed: 0.98, green: 0.95, blue: 0.87, alpha: 1).cgColor
            layer?.cornerRadius = 4
            layer?.borderColor = NSColor(srgbRed: 0.69, green: 0.63, blue: 0.48, alpha: 1).cgColor
            layer?.borderWidth = 1
        }
    }
}
