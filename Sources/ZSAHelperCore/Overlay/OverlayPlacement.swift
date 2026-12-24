import CoreGraphics

/// Where the overlay goes on a screen: centred at the bottom, above the Dock, and never larger than the screen.
public struct OverlayPlacement: Equatable, Sendable {
    private static let bottomMargin = 48.0
    private static let gap = 12.0

    public let scale: Double
    public let origin: CGPoint

    /// - Parameters:
    ///   - size: of the overlay at its original scale.
    ///   - scale: the chosen one, reduced when it does not fit.
    ///   - area: of the screen that is free of the menu bar and the Dock.
    public init(size: CGSize, scale: Double, in area: CGRect) {
        let widest = (area.width - 2 * Self.gap) / size.width
        let tallest = (area.height - Self.bottomMargin - Self.gap) / size.height
        self.scale = min(scale, widest, tallest)
        origin = CGPoint(
            x: (area.midX - size.width * self.scale / 2).rounded(), y: (area.minY + Self.bottomMargin).rounded()
        )
    }
}
