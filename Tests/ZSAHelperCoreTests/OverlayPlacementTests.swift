import CoreGraphics
import Testing
@testable import ZSAHelperCore

@Suite("Overlay placement")
struct OverlayPlacementTests {
    let size = CGSize(width: 926, height: 374)
    let area = CGRect(x: -1920, y: 70, width: 1920, height: 985)

    private func frame(
        _ position: OverlayPosition, scale: Double = 1, in area: CGRect
    ) -> CGRect {
        let placement = OverlayPlacement(size: size, scale: scale, position: position, in: area)
        return CGRect(
            origin: placement.origin,
            size: CGSize(width: size.width * placement.scale, height: size.height * placement.scale)
        )
    }

    @Test(arguments: [
        (.bottomCenter, CGPoint(x: -1423, y: 118)), (.bottomLeft, CGPoint(x: -1872, y: 118)),
        (.bottomRight, CGPoint(x: -974, y: 118)), (.topCenter, CGPoint(x: -1423, y: 633)),
        (.topLeft, CGPoint(x: -1872, y: 633)), (.topRight, CGPoint(x: -974, y: 633)),
    ] as [(OverlayPosition.Preset, CGPoint)])
    func hasSixPresets(preset: OverlayPosition.Preset, origin: CGPoint) {
        #expect(frame(.preset(preset), in: area) == CGRect(origin: origin, size: size))
    }

    @Test(arguments: [
        // A laptop, where the width is what is missing, and a wide and short area.
        CGRect(x: 0, y: 70, width: 1512, height: 879), CGRect(x: 0, y: 0, width: 2560, height: 600),
    ])
    func neverGoesBeyondTheScreen(area: CGRect) {
        let corners = [(0.0, 0.0), (1, 1)].map { OverlayPosition.dragged(.init(x: $0.0, y: $0.1)) }
        for position in OverlayPosition.Preset.allCases.map(OverlayPosition.preset) + corners {
            let frame = frame(position, scale: 2, in: area)
            #expect(frame.width > size.width)
            // Its origin is rounded to whole points.
            #expect(area.insetBy(dx: -0.5, dy: -0.5).contains(frame), "\(position)")
        }
    }

    // MARK: Dragging

    @Test func staysWhereItIsDropped() {
        let dropped = CGRect(origin: CGPoint(x: -1700, y: 333), size: size)
        let place = OverlayPosition.Place(of: dropped, in: area)
        #expect(frame(.dragged(place), in: area) == dropped)
    }

    @Test func comesBackInsideTheScreen() {
        let dropped = CGRect(origin: CGPoint(x: -2500, y: 2000), size: size)
        #expect(OverlayPosition.Place(of: dropped, in: area) == OverlayPosition.Place(x: 0, y: 1))
    }

    @Test func keepsItsRelativePlaceOnAnotherScreen() {
        let corner = OverlayPosition.dragged(.init(x: 1, y: 1))
        let other = CGRect(x: 0, y: 0, width: 1512, height: 944)
        #expect(frame(corner, in: area).maxX == area.maxX)
        #expect(frame(corner, in: other).maxX == other.maxX)
        #expect(frame(corner, in: other).maxY == other.maxY)
    }

    @Test func aPlaceIsAlwaysAFraction() {
        #expect(OverlayPosition.Place(x: -3, y: 7) == OverlayPosition.Place(x: 0, y: 1))
        #expect(OverlayPosition.Place(x: .nan, y: .infinity) == OverlayPosition.Place(x: 0.5, y: 0.5))
        // As wide as the screen.
        let wide = CGRect(x: 0, y: 0, width: 1920, height: 100)
        #expect(OverlayPosition.Place(of: wide, in: area).x == 0.5)
    }

    // MARK: Screens

    @Test func followsTheFocusUnlessAScreenIsChosen() {
        let chosen = OverlayScreen(id: "B", name: "Desk")
        #expect(OverlayScreen.index(for: nil, in: ["A", "B"], focused: 1) == 1)
        #expect(OverlayScreen.index(for: nil, in: ["A", "B"], focused: nil) == 0)
        #expect(OverlayScreen.index(for: chosen, in: ["A", "B"], focused: 0) == 1)
    }

    @Test func usesTheMainOneWhileTheChosenOneIsUnplugged() {
        let chosen = OverlayScreen(id: "B", name: "Desk")
        #expect(OverlayScreen.index(for: chosen, in: ["A", nil, "C"], focused: 2) == 0)
        #expect(OverlayScreen.index(for: chosen, in: [], focused: nil) == nil)
    }

    @Test func isDroppedOnTheScreenWithMostOfIt() {
        let screens = [
            CGRect(x: 0, y: 0, width: 1512, height: 982), CGRect(x: 1512, y: -118, width: 2560, height: 1440),
        ]
        func index(x: Double) -> Int? {
            OverlayScreen.index(under: CGRect(origin: CGPoint(x: x, y: 100), size: size), in: screens)
        }
        #expect(index(x: 1000) == 0)
        #expect(index(x: 1100) == 1)
        #expect(index(x: 9000) == nil)
    }
}
