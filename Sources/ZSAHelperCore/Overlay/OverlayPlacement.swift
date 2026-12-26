import CoreGraphics

/// Where the overlay goes on a screen, never larger than it. Coordinates grow upwards, as in AppKit.
public struct OverlayPlacement: Equatable, Sendable {
    private static let margin = 48.0
    private static let gap = 12.0

    public let scale: Double
    public let origin: CGPoint

    /// - Parameters:
    ///   - size: of the overlay at its original scale.
    ///   - scale: the chosen one, reduced when it does not fit.
    ///   - area: of the screen that is free of the menu bar and the Dock.
    public init(size: CGSize, scale: Double, position: OverlayPosition, in area: CGRect) {
        let widest = (area.width - 2 * Self.gap) / size.width
        let tallest = (area.height - Self.margin - Self.gap) / size.height
        self.scale = min(scale, widest, tallest)
        let free = CGSize(width: area.width - size.width * self.scale, height: area.height - size.height * self.scale)
        let offset: CGPoint
        switch position {
        case .preset(let preset):
            let side: CGFloat = min(Self.margin, free.width / 2)
            // Written with its type: the compiler of Swift 6.1 crashes without it.
            let x: CGFloat
            switch preset.horizontal {
            case .left: x = side
            case .center: x = free.width / 2
            case .right: x = free.width - side
            }
            offset = CGPoint(x: x, y: preset.isTop ? free.height - Self.margin : Self.margin)
        case .dragged(let place):
            offset = CGPoint(x: place.x * free.width, y: place.y * free.height)
        }
        origin = CGPoint(x: (area.minX + offset.x).rounded(), y: (area.minY + offset.y).rounded())
    }
}

public enum OverlayPosition: Hashable, Sendable {
    public enum Preset: String, CaseIterable, Codable, Sendable {
        case bottomCenter, topCenter, bottomLeft, bottomRight, topLeft, topRight

        fileprivate enum Horizontal { case left, center, right }

        fileprivate var horizontal: Horizontal {
            switch self {
            case .bottomLeft, .topLeft: .left
            case .bottomCenter, .topCenter: .center
            case .bottomRight, .topRight: .right
            }
        }

        fileprivate var isTop: Bool { [.topLeft, .topCenter, .topRight].contains(self) }
    }

    /// Fractions of the free space of a screen, from its bottom left corner. They keep the overlay in the same
    /// relative place when the screen or its own size change.
    public struct Place: Hashable, Sendable {
        public let x: Double
        public let y: Double

        public init(x: Double, y: Double) {
            self.x = Self.fraction(x)
            self.y = Self.fraction(y)
        }

        /// Of an overlay dropped on a screen, brought back inside it.
        public init(of frame: CGRect, in area: CGRect) {
            let free = CGSize(width: area.width - frame.width, height: area.height - frame.height)
            self.init(
                x: free.width > 0 ? (frame.minX - area.minX) / free.width : 0.5,
                y: free.height > 0 ? (frame.minY - area.minY) / free.height : 0.5
            )
        }

        private static func fraction(_ value: Double) -> Double {
            value.isFinite ? min(max(value, 0), 1) : 0.5
        }
    }

    case preset(Preset)
    case dragged(Place)
}

/// A screen the user can choose for the overlay.
public struct OverlayScreen: Hashable, Codable, Sendable {
    /// The same after unplugging it or restarting the Mac.
    public let id: String
    /// To name it also while it is unplugged.
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    /// The index of the screen for the overlay among the connected ones, where the main one comes first.
    /// - Parameters:
    ///   - chosen: nil to follow the focus.
    ///   - focused: the screen with the focus.
    public static func index(for chosen: OverlayScreen?, in ids: [String?], focused: Int?) -> Int? {
        guard !ids.isEmpty else { return nil }
        guard let chosen else { return focused ?? 0 }
        return ids.firstIndex(of: chosen.id) ?? 0
    }

    /// The index of the screen with most of the overlay, to know where it has been dropped.
    public static func index(under frame: CGRect, in screens: [CGRect]) -> Int? {
        func covered(_ screen: CGRect) -> Double {
            let common = screen.intersection(frame)
            return common.isNull ? 0 : common.width * common.height
        }
        return screens.indices.max { covered(screens[$0]) < covered(screens[$1]) }
            .flatMap { covered(screens[$0]) > 0 ? $0 : nil }
    }
}

extension OverlayPosition.Place: Codable {
    private enum Axis: String, CodingKey { case x, y }

    public init(from decoder: any Decoder) throws {
        let axes = try decoder.container(keyedBy: Axis.self)
        self.init(x: try axes.decode(Double.self, forKey: .x), y: try axes.decode(Double.self, forKey: .y))
    }
}

extension OverlayPosition: Codable {}
