// Draws the overlay into PNG files. Run it with scripts/screenshots.sh.
import AppKit

struct Shot {
    let name: String
    var layer = 0
    var pressed: Set<Int> = []
    var keysOnly = false
}

@MainActor
func draw(_ shot: Shot, of layout: Layout, in folder: URL) throws {
    let scale = 2.0
    let margin = 24.0
    let view = OverlayView(frame: NSRect(origin: .zero, size: OverlayView.size))
    view.content = .layer(OverlayLayer(layout: layout, index: shot.layer, base: 0))
    view.pressedKeys = shot.pressed
    view.showsKeysOnly = shot.keysOnly
    let size = NSSize(width: view.bounds.width + 2 * margin, height: view.bounds.height + 2 * margin)
    guard let overlay = NSBitmapImageRep.empty(size: view.bounds.size, scale: scale),
          let image = NSBitmapImageRep.empty(size: size, scale: scale)
    else { throw CocoaError(.fileWriteUnknown) }
    view.cacheDisplay(in: view.bounds, to: overlay)

    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
    let background = NSGradient(
        starting: NSColor(srgbRed: 0.36, green: 0.42, blue: 0.62, alpha: 1),
        ending: NSColor(srgbRed: 0.62, green: 0.48, blue: 0.60, alpha: 1)
    )
    background?.draw(in: NSRect(origin: .zero, size: size), angle: -30)
    overlay.draw(
        in: NSRect(origin: NSPoint(x: margin, y: margin), size: view.bounds.size), from: .zero,
        operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil
    )
    NSGraphicsContext.current?.flushGraphics()
    try image.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(shot.name).png"))
}

extension NSBitmapImageRep {
    static func empty(size: NSSize, scale: Double) -> NSBitmapImageRep? {
        let image = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )
        image?.size = size
        return image
    }
}

let arguments = CommandLine.arguments
let layout = try Layout(json: Data(contentsOf: URL(filePath: arguments[1])))
let folder = URL(filePath: arguments[2])
for shot in [
    Shot(name: "overlay-main", layer: 1),
    Shot(name: "overlay-pressed", pressed: [14, 15, 24]),
    Shot(name: "overlay-keys-only", keysOnly: true),
] {
    try draw(shot, of: layout, in: folder)
}
