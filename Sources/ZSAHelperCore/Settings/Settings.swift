import Foundation

/// What the user can change. Values out of range are brought back into it.
public struct Settings: Equatable, Sendable {
    public enum MenuBarStyle: String, CaseIterable, Codable, Sendable {
        case icon, layer, iconAndLayer
    }

    public static let delays = 0...1000
    public static let peekTimes = 1...10
    public static let opacities = 0.3...1.0
    public static let scales = 0.5...2.0

    /// Show the overlay while a layer other than the base one is active.
    public var showsAutomatically = true
    /// In milliseconds.
    public var showDelay = 150 { didSet { showDelay = showDelay.clamped(to: Self.delays) } }
    public var hideDelay = 300 { didSet { hideDelay = hideDelay.clamped(to: Self.delays) } }
    /// In seconds, how long the peek key shows a layer.
    public var peekTime = 3 { didSet { peekTime = peekTime.clamped(to: Self.peekTimes) } }
    /// Keeps the overlay open; nil for none.
    public var pinShortcut: KeyShortcut? = .pin
    /// Opens the list of shortcuts; nil for none.
    public var listShortcut: KeyShortcut? = .list
    public var opacity = 0.92 { didSet { opacity = opacity.clamped(to: Self.opacities) } }
    public var scale = 1.0 { didSet { scale = scale.clamped(to: Self.scales) } }
    public var position = OverlayPosition.preset(.bottomCenter)
    /// Nil to follow the focus.
    public var screen: OverlayScreen?
    /// The overlay takes clicks while this is on.
    public var movesByDragging = false
    /// Without the panel behind them.
    public var showsKeysOnly = false
    public var lightsUpPressedKeys = true
    /// Hide the overlay when a key of the keyboard takes a screenshot.
    public var hidesForScreenshots = true
    /// Turn on again the layer the keyboard rested on when it returns.
    public var bringsBackBaseLayer = true
    public var menuBarStyle = MenuBarStyle.icon

    /// Layers that never show the overlay on their own, by layout id.
    private var quietLayers: [String: Set<Int>] = [:]
    /// Base layers chosen by the user, by layout id.
    private var baseLayers: [String: Int] = [:]
    /// Keys that show a layer for a moment, by layout id, as indexes of `VoyagerGeometry.keys`.
    private var peekKeys: [String: Int] = [:]

    public init() {}

    public func isQuiet(_ layer: Int, in layout: RevisionID) -> Bool {
        quietLayers[layout.layout]?.contains(layer) == true
    }

    public mutating func setQuiet(_ isQuiet: Bool, layer: Int, in layout: RevisionID) {
        var layers = quietLayers[layout.layout] ?? []
        if isQuiet {
            layers.insert(layer)
        } else {
            layers.remove(layer)
        }
        quietLayers[layout.layout] = layers.isEmpty ? nil : layers
    }

    public var hasDefaultPosition: Bool { position == Settings().position && screen == nil }

    public mutating func resetPosition() {
        position = Settings().position
        screen = nil
    }

    /// Remembers where the overlay has been dropped.
    /// - Parameter newScreen: nil on the screen where it was showing. It then keeps following the focus, or
    ///   waiting for the chosen screen to be connected again.
    public mutating func overlayDropped(at place: OverlayPosition.Place, on newScreen: OverlayScreen?) {
        position = .dragged(place)
        if let newScreen { screen = newScreen }
    }

    /// Nil when it is found out from the keyboard.
    func baseLayer(in layout: RevisionID) -> Int? {
        baseLayers[layout.layout]
    }

    /// The chosen one, unless this revision of the layout no longer has it.
    public func baseLayer(of layout: Layout) -> Int? {
        baseLayer(in: layout.id).flatMap(layout.layer)?.index
    }

    public mutating func setBaseLayer(_ layer: Int?, in layout: RevisionID) {
        baseLayers[layout.layout] = layer
    }

    /// The key that shows, for a moment, a layer that does not show the overlay on its own.
    public func peekKey(in layout: RevisionID) -> Int? {
        peekKeys[layout.layout].flatMap { VoyagerGeometry.keys.indices.contains($0) ? $0 : nil }
    }

    public mutating func setPeekKey(_ key: Int?, in layout: RevisionID) {
        peekKeys[layout.layout] = key
    }
}

/// A global shortcut.
public struct KeyShortcut: Equatable, Codable, Sendable {
    /// Virtual key code of macOS, which does not depend on the keyboard layout.
    public let keyCode: Int
    /// Name of the key when it was chosen, e.g. `K`.
    public let key: String
    public let modifiers: Layout.Modifiers

    /// Nil without a modifier that keeps it apart from typing. Function keys do not need one.
    public init?(keyCode: Int, key: String, modifiers: Layout.Modifiers) {
        let isFunctionKey = key.wholeMatch(of: /F\d+/) != nil
        guard !key.isEmpty, isFunctionKey || !modifiers.isDisjoint(with: [.control, .option, .command]) else {
            return nil
        }
        self.keyCode = keyCode
        self.key = key
        self.modifiers = modifiers
    }

    /// Control + Option + Command + K.
    public static let pin = KeyShortcut(keyCode: 40, key: "K", modifiers: [.control, .option, .command])!
    /// Control + Option + Command + /.
    public static let list = KeyShortcut(keyCode: 44, key: "/", modifiers: [.control, .option, .command])!

    /// As macOS shows it in menus, e.g. `⌃⌥⌘K`.
    public var title: String { modifiers.symbols + key }
}

extension Layout.Modifiers: Codable {}

// MARK: - Saving

extension Settings {
    private enum Field: String, CodingKey {
        case showsAutomatically, showDelay, hideDelay, pinShortcut, listShortcut, opacity, scale, menuBarStyle
        case lightsUpPressedKeys, bringsBackBaseLayer, hidesForScreenshots
        case position, screen, movesByDragging, showsKeysOnly
        case quietLayers, baseLayers, peekKeys, peekTime
    }
}

extension Settings: Codable {
    /// Fields that are missing or damaged keep their default value, without losing the others.
    public init(from decoder: any Decoder) throws {
        self.init()
        let fields = try decoder.container(keyedBy: Field.self)
        func read<Value: Decodable>(_ field: Field, _ use: (Value) -> Void) {
            if let value = try? fields.decode(Value.self, forKey: field) { use(value) }
        }
        read(.showsAutomatically) { showsAutomatically = $0 }
        read(.showDelay) { showDelay = $0 }
        read(.hideDelay) { hideDelay = $0 }
        read(.opacity) { opacity = $0 }
        read(.scale) { scale = $0 }
        read(.menuBarStyle) { menuBarStyle = $0 }
        read(.lightsUpPressedKeys) { lightsUpPressedKeys = $0 }
        read(.bringsBackBaseLayer) { bringsBackBaseLayer = $0 }
        read(.hidesForScreenshots) { hidesForScreenshots = $0 }
        read(.position) { position = $0 }
        read(.screen) { screen = $0 }
        read(.movesByDragging) { movesByDragging = $0 }
        read(.showsKeysOnly) { showsKeysOnly = $0 }
        read(.quietLayers) { quietLayers = $0 }
        read(.baseLayers) { baseLayers = $0 }
        read(.peekKeys) { peekKeys = $0 }
        read(.peekTime) { peekTime = $0 }
        func readShortcut(_ field: Field, _ use: (KeyShortcut?) -> Void) {
            if (try? fields.decodeNil(forKey: field)) == true { use(nil) } else { read(field) { use($0) } }
        }
        readShortcut(.pinShortcut) { pinShortcut = $0 }
        readShortcut(.listShortcut) { listShortcut = $0 }
        clampAll()
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: Field.self)
        try fields.encode(showsAutomatically, forKey: .showsAutomatically)
        try fields.encode(showDelay, forKey: .showDelay)
        try fields.encode(hideDelay, forKey: .hideDelay)
        // Written also when there is none, to tell it from never having chosen one.
        try fields.encode(pinShortcut, forKey: .pinShortcut)
        try fields.encode(listShortcut, forKey: .listShortcut)
        try fields.encode(opacity, forKey: .opacity)
        try fields.encode(scale, forKey: .scale)
        try fields.encode(menuBarStyle, forKey: .menuBarStyle)
        try fields.encode(lightsUpPressedKeys, forKey: .lightsUpPressedKeys)
        try fields.encode(bringsBackBaseLayer, forKey: .bringsBackBaseLayer)
        try fields.encode(hidesForScreenshots, forKey: .hidesForScreenshots)
        try fields.encode(position, forKey: .position)
        try fields.encodeIfPresent(screen, forKey: .screen)
        try fields.encode(movesByDragging, forKey: .movesByDragging)
        try fields.encode(showsKeysOnly, forKey: .showsKeysOnly)
        try fields.encode(quietLayers, forKey: .quietLayers)
        try fields.encode(baseLayers, forKey: .baseLayers)
        try fields.encode(peekKeys, forKey: .peekKeys)
        try fields.encode(peekTime, forKey: .peekTime)
    }

    /// Property observers do not run inside an initialiser.
    private mutating func clampAll() {
        showDelay = showDelay.clamped(to: Self.delays)
        hideDelay = hideDelay.clamped(to: Self.delays)
        peekTime = peekTime.clamped(to: Self.peekTimes)
        opacity = opacity.clamped(to: Self.opacities)
        scale = scale.clamped(to: Self.scales)
    }
}

/// Keeps the settings between runs of the app.
public struct SettingsStore {
    private static let key = "settings"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> Settings {
        guard let data = defaults.data(forKey: Self.key) else { return Settings() }
        return (try? JSONDecoder().decode(Settings.self, from: data)) ?? Settings()
    }

    public func save(_ settings: Settings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: Self.key)
    }
}

extension Comparable {
    fileprivate func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
