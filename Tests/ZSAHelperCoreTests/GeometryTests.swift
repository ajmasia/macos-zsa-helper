import Testing
@testable import ZSAHelperCore

@Suite("Voyager geometry")
struct GeometryTests {
    private let keys = VoyagerGeometry.keys

    @Test func hasEveryKeyOnce() {
        #expect(keys.count == Layout.keyCount)
        #expect(Set(keys.map(\.matrix)).count == Layout.keyCount)
    }

    @Test func fillsTheBoard() {
        #expect(keys.map(\.x).max() == VoyagerGeometry.width - 1)
        #expect(keys.map(\.y).max() == VoyagerGeometry.height - 1)
        #expect(keys.map(\.x).min() == 0)
        #expect(keys.map(\.y).min() == 0)
    }

    @Test func keysDoNotOverlap() {
        for (index, key) in keys.enumerated() {
            for other in keys[(index + 1)...] {
                #expect(abs(key.x - other.x) >= 1 || abs(key.y - other.y) >= 1)
            }
        }
    }

    @Test func halvesMirrorEachOther() {
        let left = Set(keys[..<26].map { [VoyagerGeometry.width - 1 - $0.x, $0.y] })
        #expect(left == Set(keys[26...].map { [$0.x, $0.y] }))
    }

    /// The same positions as in `keyboard.json`: Q is on row 1, column 2.
    @Test func followsTheOrderOfOryx() throws {
        let layer = try Layout(json: Fixture.oryx.data).layers[0]
        #expect(layer.keys[7].tap?.code == "KC_Q")
        #expect(keys[7].matrix == MatrixPosition(row: 1, column: 2))
        #expect(layer.keys[24].tap?.code == "KC_SPACE")
        #expect(keys[24].y == 4.5)
    }

    @Test func namesTheKeys() {
        #expect(VoyagerGeometry.name(ofKey: 0) == "Left half, row 1, column 1")
        #expect(VoyagerGeometry.name(ofKey: 23) == "Left half, row 4, column 6")
        #expect(VoyagerGeometry.name(ofKey: 25) == "Left thumb, key 2")
        #expect(VoyagerGeometry.name(ofKey: 39) == "Right half, row 3, column 2")
        #expect(VoyagerGeometry.name(ofKey: 50) == "Right thumb, key 1")
    }

    @Test(arguments: Layout.Navigator.Side.allCases)
    func placesTheNavigatorWithoutTouchingAKey(side: Layout.Navigator.Side) {
        let place = VoyagerGeometry.navigatorOrigin(side)
        #expect(VoyagerGeometry.keys.allSatisfy { abs($0.x - place.x) >= 1 || abs($0.y - place.y) >= 1 })
        // Next to the inner column of its half.
        #expect(place.x == (side == .left ? 6 : 9))
    }
}
