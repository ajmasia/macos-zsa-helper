// Draws the app icon into an .iconset folder. Run it with scripts/make-icon.sh.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> CGColor {
    CGColor(srgbRed: red, green: green, blue: blue, alpha: 1)
}

func appIcon(pixels: Int) -> CGImage {
    let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    // Apple's grid: an 824 point rounded square centred in 1024, here with the origin at the top.
    let scale = CGFloat(pixels) / 1024
    context.translateBy(x: 0, y: CGFloat(pixels))
    context.scaleBy(x: scale, y: -scale)
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)

    context.saveGState()
    context.addPath(CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil))
    context.clip()
    let gradient = CGGradient(
        colorsSpace: nil, colors: [color(0.24, 0.28, 0.38), color(0.13, 0.15, 0.21)] as CFArray, locations: nil
    )!
    context.drawLinearGradient(
        gradient, start: CGPoint(x: 512, y: body.minY), end: CGPoint(x: 512, y: body.maxY), options: []
    )
    context.restoreGState()

    let side: CGFloat = 540
    context.translateBy(x: 512 - side / 2, y: 512 - side / 2)
    context.scaleBy(x: side / KeyboardGlyph.side, y: side / KeyboardGlyph.side)
    for key in KeyboardGlyph.keys {
        context.setFillColor(key == KeyboardGlyph.litKey ? color(0.36, 0.85, 0.76) : color(0.93, 0.93, 0.93))
        context.addPath(key)
        context.fillPath()
    }
    return context.makeImage()!
}

let folder = URL(filePath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
// Nothing under 64 pixels: macOS does not recognise the shape there and puts a grey frame around it.
// It scales the larger ones down instead.
for points in [32, 128, 256, 512] {
    for (scale, suffix) in [(1, ""), (2, "@2x")] where points * scale >= 64 {
        let file = folder.appending(path: "icon_\(points)x\(points)\(suffix).png")
        let destination = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, appIcon(pixels: points * scale), nil)
        guard CGImageDestinationFinalize(destination) else { fatalError("Cannot write \(file.path)") }
    }
}
