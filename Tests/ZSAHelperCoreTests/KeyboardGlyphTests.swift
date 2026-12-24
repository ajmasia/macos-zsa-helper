import CoreGraphics
import Testing
@testable import ZSAHelperCore

@Suite("Keyboard glyph")
struct KeyboardGlyphTests {
    @Test func fitsInItsSquare() {
        let square = CGRect(x: 0, y: 0, width: KeyboardGlyph.side, height: KeyboardGlyph.side)
        #expect(KeyboardGlyph.keys.count == 13)
        #expect(KeyboardGlyph.keys.allSatisfy { square.contains($0.boundingBoxOfPath) })
    }

    /// Keys that touch become a blot in the menu bar.
    @Test func keysDoNotTouch() {
        for (index, key) in KeyboardGlyph.keys.enumerated() {
            for other in KeyboardGlyph.keys[(index + 1)...] {
                #expect(!key.intersects(other))
            }
        }
    }

    @Test func lightsUpOneOfItsKeys() {
        #expect(KeyboardGlyph.keys.filter { $0 == KeyboardGlyph.litKey }.count == 1)
    }
}
