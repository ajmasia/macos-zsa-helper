import AppKit
import ZSAHelperCore

/// Draws a layer, or a message when there is none.
final class OverlayView: NSView {
    var content = OverlayModel.Content.message("") {
        didSet {
            guard content != oldValue else { return }
            labels = if case .layer(let layer) = content { layer.labels } else { [] }
            needsDisplay = true
        }
    }

    /// Indexes of `VoyagerGeometry.keys`.
    var pressedKeys: Set<Int> = [] {
        didSet {
            if pressedKeys != oldValue { needsDisplay = true }
        }
    }

    var isCapsLockOn = false {
        didSet {
            if isCapsLockOn != oldValue { needsDisplay = true }
        }
    }

    /// Without the panel behind the keys.
    var showsKeysOnly = false {
        didSet {
            if showsKeysOnly != oldValue { needsDisplay = true }
        }
    }

    enum Mouse { case pressed, dragged, released }
    /// Only called when the window takes clicks.
    var onMouse: ((Mouse) -> Void)?

    var hasCapsLockKey: Bool { labels.contains(where: \.isCapsLock) }

    private var labels: [KeyLabel] = []

    /// 1 is the original size.
    var scale: CGFloat = 1 {
        didSet {
            guard scale != oldValue else { return }
            setFrameSize(NSSize(width: Self.size.width * scale, height: Self.size.height * scale))
            needsDisplay = true
        }
    }

    override var isFlipped: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onMouse?(.pressed) }
    override func mouseDragged(with event: NSEvent) { onMouse?(.dragged) }
    override func mouseUp(with event: NSEvent) { onMouse?(.released) }

    static let size = NSSize(
        width: board.width + padding.left + padding.right,
        height: board.height + padding.top + padding.bottom + titleHeight
    )

    private static let keySize: CGFloat = 50
    private static let keyGap: CGFloat = 6
    private static let unit = keySize + keyGap
    private static let board = NSSize(
        width: VoyagerGeometry.width * unit - keyGap, height: VoyagerGeometry.height * unit - keyGap
    )
    private static let padding = NSEdgeInsets(top: 12, left: 18, bottom: 18, right: 18)
    private static let titleHeight: CGFloat = 28
    private static let titleDot: CGFloat = 18
    /// To fit between the halves.
    private static let widestPillTitle: CGFloat = 180
    private static var titleAttributes: [NSAttributedString.Key: Any] {
        [.font: NSFont.systemFont(ofSize: 14, weight: .bold), .foregroundColor: NSColor(hex: 0xe8e8ec)]
    }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.cgContext.scaleBy(x: scale, y: scale)
        let bounds = NSRect(origin: .zero, size: Self.size)
        switch content {
        case .message(let text):
            let font = NSFont.systemFont(ofSize: 16)
            let width = min(bounds.width, ceil(text.size(withAttributes: [.font: font]).width) + 96)
            let area = NSRect(x: bounds.midX - width / 2, y: bounds.maxY - 76, width: width, height: 76)
            drawPanel(in: area)
            draw(text, font: font, color: NSColor(hex: 0xd7d7de), centredIn: area.insetBy(dx: 46, dy: 0))
        case .layer(let layer):
            if showsKeysOnly {
                drawTitlePill(of: layer)
            } else {
                drawPanel(in: bounds)
                drawTitle(of: layer, in: NSRect(
                    x: Self.padding.left, y: Self.padding.top,
                    width: Self.board.width, height: titleSize(of: layer).height
                ))
            }
            for (index, label) in labels.enumerated() {
                let key = VoyagerGeometry.keys[index]
                draw(label, isPressed: pressedKeys.contains(index), in: Self.frame(x: key.x, y: key.y))
            }
            for navigator in layer.navigators {
                let place = VoyagerGeometry.navigatorOrigin(navigator.side)
                drawNavigator(isActive: layer.isActive(navigator), in: Self.frame(x: place.x, y: place.y))
            }
        }
    }

    /// Of a key, or something as big, at a place in key units.
    private static func frame(x: Double, y: Double) -> NSRect {
        NSRect(x: padding.left + x * unit, y: padding.top + titleHeight + y * unit, width: keySize, height: keySize)
    }

    private func drawNavigator(isActive: Bool, in area: NSRect) {
        let circle = NSBezierPath(ovalIn: area.insetBy(dx: 1, dy: 1))
        circle.lineWidth = 2
        NSColor(hex: isActive ? 0x3584e4 : 0x34353c).setFill()
        circle.fill()
        NSColor(hex: isActive ? 0x62a0ea : 0x4a4b53).setStroke()
        circle.stroke()
    }

    /// In the corner of the Caps Lock key while it is on.
    private func drawLight(in key: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let color = NSColor(hex: 0x57e389)
        let glow = NSShadow()
        glow.shadowColor = color.withAlphaComponent(0.6)
        glow.shadowBlurRadius = 4
        glow.set()
        color.setFill()
        NSBezierPath(ovalIn: NSRect(x: key.maxX - 11, y: key.minY + 5, width: 6, height: 6)).fill()
    }

    private func drawPanel(in area: NSRect) {
        let panel = NSBezierPath(roundedRect: area.insetBy(dx: 0.5, dy: 0.5), xRadius: 15, yRadius: 15)
        NSColor(hex: 0x222226).setFill()
        panel.fill()
        NSColor(white: 1, alpha: 0.07).setStroke()
        panel.stroke()
    }

    /// Between the halves, next to the row of numbers.
    private func drawTitlePill(of layer: OverlayLayer) {
        var size = titleSize(of: layer)
        size.width = min(size.width, Self.widestPillTitle)
        let row = Self.frame(x: 0, y: VoyagerGeometry.keys[0].y)
        let pill = NSRect(
            x: Self.size.width / 2 - size.width / 2 - 12, y: row.midY - size.height / 2 - 4,
            width: size.width + 24, height: size.height + 8
        )
        NSColor(hex: 0x222226).setFill()
        NSBezierPath(roundedRect: pill, xRadius: pill.height / 2, yRadius: pill.height / 2).fill()
        drawTitle(of: layer, in: pill.insetBy(dx: 12, dy: 4))
    }

    /// With the dot of its colour.
    private func titleSize(of layer: OverlayLayer) -> NSSize {
        let text = layer.title.size(withAttributes: Self.titleAttributes)
        let dot: CGFloat = layer.color.flatMap(NSColor.init(css:)) == nil ? 0 : Self.titleDot
        return NSSize(width: ceil(text.width) + dot, height: ceil(text.height))
    }

    private func drawTitle(of layer: OverlayLayer, in area: NSRect) {
        var area = area
        if let color = layer.color.flatMap(NSColor.init(css:)) {
            color.setFill()
            NSBezierPath(ovalIn: NSRect(x: area.minX, y: area.midY - 5, width: 10, height: 10)).fill()
            area.origin.x += Self.titleDot
            area.size.width -= Self.titleDot
        }
        layer.title.draw(
            with: area, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: Self.titleAttributes
        )
    }

    private func draw(_ label: KeyLabel, isPressed: Bool, in key: NSRect) {
        let style = KeyStyle(label, isPressed: isPressed)
        style.background.setFill()
        NSBezierPath(roundedRect: key, xRadius: 8, yRadius: 8).fill()

        var main = key.insetBy(dx: 2, dy: 3)
        // A key that sets a colour shows it as a dot: dark colours are unreadable as text.
        if let color = label.color.flatMap(NSColor.init(css:)) {
            main.size.height -= 12
            color.setFill()
            NSBezierPath(ovalIn: NSRect(x: key.midX - 4, y: key.maxY - 14, width: 8, height: 8)).fill()
        } else if let sub = label.sub {
            main.size.height -= 12
            let line = NSRect(x: main.minX, y: key.maxY - 16, width: main.width, height: 13)
            let width = sub.size(withAttributes: [.font: NSFont.systemFont(ofSize: 9)]).width
            let size = max(7, min(9, 9 * line.width / width))
            draw(sub, font: .systemFont(ofSize: size), color: style.sub, centredIn: line, wraps: false)
        }
        let size: CGFloat = switch label.main.count {
        case ...2: 17
        case ...5: 12
        default: 10
        }
        draw(label.main, font: .systemFont(ofSize: size, weight: .semibold), color: style.main, centredIn: main)
        if label.isCapsLock, isCapsLockOn { drawLight(in: key) }
    }

    private func draw(_ text: String, font: NSFont, color: NSColor, centredIn area: NSRect, wraps: Bool = true) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = wraps ? .byWordWrapping : .byTruncatingTail
        let string = NSAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: color, .paragraphStyle: paragraph,
        ])
        let height = min(area.height, ceil(string.boundingRect(
            with: NSSize(width: area.width, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin
        ).height))
        string.draw(
            with: NSRect(x: area.minX, y: area.midY - height / 2, width: area.width, height: height),
            options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine]
        )
    }
}

private struct KeyStyle {
    var background = NSColor(hex: 0x34353c)
    var main = NSColor(hex: 0xf4f4f6)
    var sub = NSColor(white: 1, alpha: 0.5)

    init(_ label: KeyLabel, isPressed: Bool) {
        if isPressed {
            background = NSColor(hex: 0x3584e4)
            main = .white
            sub = NSColor(white: 1, alpha: 0.8)
            return
        }
        switch label.kind {
        case .character: break
        case .action: main = NSColor(hex: 0xd7d7de)
        case .modifier: main = NSColor(hex: 0xffd27a)
        case .layer:
            background = NSColor(hex: 0x2d3a52)
            main = NSColor(hex: 0x9fc3ff)
        case .empty: background = NSColor(hex: 0x27282d)
        }
        if label.isInherited {
            background = NSColor(hex: 0x2a2b30)
            main = NSColor(hex: 0xf4f4f6).withAlphaComponent(0.35)
            sub = NSColor(white: 1, alpha: 0.22)
        }
    }
}

extension NSColor {
    fileprivate convenience init(hex: Int) {
        self.init(
            srgbRed: CGFloat(hex >> 16 & 0xff) / 255, green: CGFloat(hex >> 8 & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: 1
        )
    }

    /// From a colour set in Oryx, e.g. `#ff0000`.
    fileprivate convenience init?(css: String) {
        guard css.count == 7, css.hasPrefix("#"), let hex = Int(css.dropFirst(), radix: 16) else { return nil }
        self.init(hex: hex)
    }
}
