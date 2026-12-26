/// Identifies one revision of an Oryx layout, e.g. `aOa9o` and `nlzDl9`.
public struct RevisionID: Hashable, Sendable {
    public let layout: String
    public let revision: String

    /// Nil unless both ids are like the ones from Oryx, so they are safe in file names.
    public init?(layout: String, revision: String) {
        guard Self.isValid(layout), Self.isValid(revision) else { return nil }
        self.layout = layout
        self.revision = revision
    }

    private static func isValid(_ id: String) -> Bool {
        (1...32).contains(id.count) && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }
}

/// A Voyager layout as designed in Oryx.
public struct Layout: Equatable, Sendable {
    /// Number of keys on a Voyager.
    public static let keyCount = 52

    public let id: RevisionID
    public let title: String
    /// Sorted by index.
    public let layers: [Layer]
    /// Navigator modules, left before right.
    public let navigators: [Navigator]
    /// Nil when the source does not say, as copies saved before the app asked for them.
    public var combos: [Combo]?

    public func layer(_ index: Int) -> Layer? {
        layers.first { $0.index == index }
    }

    public struct Layer: Equatable, Sendable {
        public let index: Int
        public let title: String
        /// Colour set in Oryx, e.g. `#ffffff`.
        public let color: String?
        /// In Oryx order.
        public let keys: [Key]
    }

    public struct Key: Equatable, Sendable {
        public var tap: Action?
        public var hold: Action?
        public var doubleTap: Action?
        public var tapHold: Action?
        public var customLabel: String?
    }

    /// Keys that do something else when they are pressed at once.
    public struct Combo: Equatable, Sendable {
        /// In Oryx order, as in `Layer.keys`.
        public let keys: [Int]
        public let layer: Int
        public let action: Action
    }

    /// One behaviour of a key.
    public struct Action: Equatable, Sendable {
        /// QMK keycode as Oryx names it: `KC_A`, `MO`, `OSM`, `QK_BOOT`…
        public var code: String
        /// Target of layer actions such as `MO`.
        public var layer: Int?
        /// Modifiers wrapped around the keycode.
        public var modifiers: Modifiers = []
        /// The ones of `modifiers` that are of the right side.
        public var rightModifiers: Modifiers = []
        /// Modifier of a one-shot modifier (`OSM`), e.g. `MOD_RALT`.
        public var modifier: String?
        /// Colour set by an `RGB` action.
        public var color: String?
    }

    public struct Modifiers: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }

        public static let control = Modifiers(rawValue: 1 << 0)
        public static let shift = Modifiers(rawValue: 1 << 1)
        public static let option = Modifiers(rawValue: 1 << 2)
        /// The right Option key, which types other characters on many layouts.
        public static let rightOption = Modifiers(rawValue: 1 << 3)
        public static let command = Modifiers(rawValue: 1 << 4)
    }

    /// A ZSA Navigator attached to one half of the keyboard.
    public struct Navigator: Equatable, Sendable {
        public enum Side: String, CaseIterable, Sendable { case left, right }
        public enum Kind: String, Sendable { case trackpad, trackball, unknown }

        public let side: Side
        public let kind: Kind
        /// Layer turned on while the pointer moves.
        public var autoMouseLayer: Int?
    }
}
