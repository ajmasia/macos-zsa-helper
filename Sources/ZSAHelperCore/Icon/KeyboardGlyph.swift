import CoreGraphics

/// The app's symbol: half a split keyboard, with staggered columns and a tilted thumb key.
public enum KeyboardGlyph {
    /// Side of the square it is drawn in. The origin is the top left corner.
    public static let side: CGFloat = 18

    public static var keys: [CGPath] { fingerKeys.flatMap { $0 } + [thumbKey] }
    /// The key lit up in the app icon.
    public static var litKey: CGPath { fingerKeys[2][1] }

    private static var fingerKeys: [[CGPath]] {
        [1.8, 0.6, 0, 1.2].enumerated().map { column, stagger in
            (0..<3).map { row in
                key(CGRect(x: 1.2 + 4 * CGFloat(column), y: 1.2 + stagger + 4 * CGFloat(row), width: 3.2, height: 3.2))
            }
        }
    }

    private static var thumbKey: CGPath {
        let frame = CGRect(x: 11.6, y: 14, width: 5, height: 3)
        var tilt = CGAffineTransform(translationX: frame.midX, y: frame.midY)
            .rotated(by: 14 * .pi / 180)
            .translatedBy(x: -frame.midX, y: -frame.midY)
        return key(frame).copy(using: &tilt)!
    }

    private static func key(_ frame: CGRect) -> CGPath {
        CGPath(roundedRect: frame, cornerWidth: 0.9, cornerHeight: 0.9, transform: nil)
    }
}
