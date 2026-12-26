/// Where a switch is in the keyboard's matrix, as key events report it.
public struct MatrixPosition: Hashable, Sendable {
    public let row: Int
    public let column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }
}

/// The physical shape of a Voyager. Lengths are in key units: 1 is the width of a key and its gap.
public enum VoyagerGeometry {
    public struct Key: Equatable, Sendable {
        public let matrix: MatrixPosition
        /// Top left corner.
        public let x: Double
        public let y: Double

        fileprivate init(row: Int, column: Int, x: Double, y: Double) {
            matrix = MatrixPosition(row: row, column: column)
            self.x = x
            self.y = y
        }
    }

    /// Where a key is, for people, e.g. `Right half, row 3, column 2`. Counted from the left and the top.
    public static func name(ofKey index: Int) -> String {
        let isLeft = index < 26
        let side = isLeft ? "Left" : "Right"
        let position = isLeft ? index : index - 26
        return position < 24
            ? "\(side) half, row \(position / 6 + 1), column \(position % 6 + 1)"
            : "\(side) thumb, key \(position - 23)"
    }

    public static func index(of matrix: MatrixPosition) -> Int? {
        keys.firstIndex { $0.matrix == matrix }
    }

    /// Top left corner of a Navigator, as big as a key and next to the inner column of its half.
    public static func navigatorOrigin(_ side: Layout.Navigator.Side) -> (x: Double, y: Double) {
        (side == .left ? 6 : 9, 1.925)
    }

    public static let width = 16.0
    public static let height = 5.75

    /// In Oryx order: left half by rows (0–23) and its thumbs (24–25), then right half by rows
    /// (26–49) and its thumbs (50–51). From `keyboards/zsa/voyager/keyboard.json` in ZSA's QMK fork.
    public static let keys: [Key] = [
        // Left half
        .init(row: 0, column: 1, x: 0, y: 0.5), .init(row: 0, column: 2, x: 1, y: 0.5),
        .init(row: 0, column: 3, x: 2, y: 0.25), .init(row: 0, column: 4, x: 3, y: 0),
        .init(row: 0, column: 5, x: 4, y: 0.25), .init(row: 0, column: 6, x: 5, y: 0.5),
        .init(row: 1, column: 1, x: 0, y: 1.5), .init(row: 1, column: 2, x: 1, y: 1.5),
        .init(row: 1, column: 3, x: 2, y: 1.25), .init(row: 1, column: 4, x: 3, y: 1),
        .init(row: 1, column: 5, x: 4, y: 1.25), .init(row: 1, column: 6, x: 5, y: 1.5),
        .init(row: 2, column: 1, x: 0, y: 2.5), .init(row: 2, column: 2, x: 1, y: 2.5),
        .init(row: 2, column: 3, x: 2, y: 2.25), .init(row: 2, column: 4, x: 3, y: 2),
        .init(row: 2, column: 5, x: 4, y: 2.25), .init(row: 2, column: 6, x: 5, y: 2.5),
        .init(row: 3, column: 1, x: 0, y: 3.5), .init(row: 3, column: 2, x: 1, y: 3.5),
        .init(row: 3, column: 3, x: 2, y: 3.25), .init(row: 3, column: 4, x: 3, y: 3),
        .init(row: 3, column: 5, x: 4, y: 3.25), .init(row: 4, column: 4, x: 5, y: 3.5),
        // Left thumbs
        .init(row: 5, column: 0, x: 5, y: 4.5), .init(row: 5, column: 1, x: 6, y: 4.75),
        // Right half
        .init(row: 6, column: 0, x: 10, y: 0.5), .init(row: 6, column: 1, x: 11, y: 0.25),
        .init(row: 6, column: 2, x: 12, y: 0), .init(row: 6, column: 3, x: 13, y: 0.25),
        .init(row: 6, column: 4, x: 14, y: 0.5), .init(row: 6, column: 5, x: 15, y: 0.5),
        .init(row: 7, column: 0, x: 10, y: 1.5), .init(row: 7, column: 1, x: 11, y: 1.25),
        .init(row: 7, column: 2, x: 12, y: 1), .init(row: 7, column: 3, x: 13, y: 1.25),
        .init(row: 7, column: 4, x: 14, y: 1.5), .init(row: 7, column: 5, x: 15, y: 1.5),
        .init(row: 8, column: 0, x: 10, y: 2.5), .init(row: 8, column: 1, x: 11, y: 2.25),
        .init(row: 8, column: 2, x: 12, y: 2), .init(row: 8, column: 3, x: 13, y: 2.25),
        .init(row: 8, column: 4, x: 14, y: 2.5), .init(row: 8, column: 5, x: 15, y: 2.5),
        .init(row: 10, column: 2, x: 10, y: 3.5), .init(row: 9, column: 1, x: 11, y: 3.25),
        .init(row: 9, column: 2, x: 12, y: 3), .init(row: 9, column: 3, x: 13, y: 3.25),
        .init(row: 9, column: 4, x: 14, y: 3.5), .init(row: 9, column: 5, x: 15, y: 3.5),
        // Right thumbs
        .init(row: 11, column: 5, x: 9, y: 4.75), .init(row: 11, column: 6, x: 10, y: 4.5),
    ]
}
