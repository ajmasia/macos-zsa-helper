import AppKit
import ZSAHelperCore

/// What the menu bar shows: the icon, the active layer or both. Templates, so macOS gives them the
/// colour of the menu bar.
@MainActor
enum MenuBarImage {
    private static let height = KeyboardGlyph.side
    private static let gap: CGFloat = 5

    static func make(_ style: Settings.MenuBarStyle, layer: String?) -> NSImage {
        guard let layer, style != .icon else {
            return image(width: KeyboardGlyph.side, name: "ZSA Helper", draw: drawIcon)
        }
        let font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        let text = NSAttributedString(string: layer, attributes: [.font: font])
        let chip = ceil(text.size().width) + 12
        let left = style == .iconAndLayer ? KeyboardGlyph.side + gap : 0
        return image(width: left + chip, name: "ZSA Helper, layer \(layer)") { context in
            if style == .iconAndLayer { drawIcon(context) }
            draw(text, in: NSRect(x: left, y: 1, width: chip, height: height - 2), context)
        }
    }

    private static func image(
        width: CGFloat, name: String, draw: @escaping (CGContext) -> Void
    ) -> NSImage {
        let image = NSImage(size: NSSize(width: width, height: height), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            draw(context)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = name
        return image
    }

    private static func drawIcon(_ context: CGContext) {
        KeyboardGlyph.keys.forEach(context.addPath)
        context.fillPath()
    }

    /// A filled chip with the text cut out of it.
    private static func draw(_ text: NSAttributedString, in chip: NSRect, _ context: CGContext) {
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.addPath(CGPath(roundedRect: chip, cornerWidth: 4, cornerHeight: 4, transform: nil))
        context.fillPath()
        context.setBlendMode(.destinationOut)
        let size = text.size()
        text.draw(at: NSPoint(x: chip.midX - size.width / 2, y: chip.midY - size.height / 2))
        context.endTransparencyLayer()
    }
}
