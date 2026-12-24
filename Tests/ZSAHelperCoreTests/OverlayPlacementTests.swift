import CoreGraphics
import Testing
@testable import ZSAHelperCore

@Suite("Overlay placement")
struct OverlayPlacementTests {
    let size = CGSize(width: 926, height: 374)

    @Test func centresItAboveTheDock() {
        let area = CGRect(x: -1920, y: 70, width: 1920, height: 985)
        let placement = OverlayPlacement(size: size, scale: 1, in: area)
        #expect(placement.scale == 1)
        #expect(placement.origin == CGPoint(x: -1423, y: 118))
    }

    @Test(arguments: [
        // A laptop, where the width is what is missing, and a wide and short area.
        CGRect(x: 0, y: 70, width: 1512, height: 879), CGRect(x: 0, y: 0, width: 2560, height: 600),
    ])
    func neverGoesBeyondTheScreen(area: CGRect) {
        let placement = OverlayPlacement(size: size, scale: 2, in: area)
        let frame = CGRect(
            origin: placement.origin,
            size: CGSize(width: size.width * placement.scale, height: size.height * placement.scale)
        )
        #expect(placement.scale > 1)
        #expect(area.contains(frame))
    }
}
