import Foundation

/// Remembers the layer the keyboard rests on, by layout, and turns it on again when the keyboard returns:
/// without power, the keyboard forgets it and starts on its first layer.
@MainActor
public final class BaseLayerMemory {
    /// Called with the layer to turn on.
    public var onReturn: (@MainActor (Int) -> Void)?

    /// It remembers the layer anyway.
    public var isOn = true

    private static let key = "restingLayers"
    /// Older firmware does not say its layer on connecting, only when it changes.
    private static let minimumProtocolVersion = 6
    private let defaults: UserDefaults
    /// The keyboard has already been brought back to its layer, or did not need it.
    private var hasReturned = false
    /// Layers it rested on before its layout was known, which may be the ones of a Navigator.
    private var earlyLayers: Set<Int> = []
    /// The keyboard was found resting on a layer, which may turn out to be held or of a Navigator.
    private var found: (layout: String, previous: RememberedLayer?)?
    /// The layer asked for, until the keyboard leaves its first one.
    private var asked: Int?

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// - Parameter resting: the layer the keyboard was seen resting on. Nil until it does.
    public func update(status: KeyboardStatus, layout: CurrentLayout.State, resting: Int?) {
        guard case .connected = status.link else { return forgetConnection() }
        guard let version = status.protocolVersion, version >= Self.minimumProtocolVersion else { return }
        if resting == nil { undoFound() }
        guard let active = status.layer, let layout = Self.flashed(layout, on: status),
              let first = layout.layers.first?.index
        else {
            if let resting { earlyLayers.insert(resting) }
            return
        }
        if active != first { asked = nil }
        if !hasReturned, let layer = layerToBringBack(active: active, resting: resting, first: first, in: layout) {
            asked = layer
            // It may fail at once and call this again: nothing here is up to date after it.
            onReturn?(layer)
        } else if asked == nil, let resting, resting == active {
            // While asked, it rests on its first layer, which is not what the user chose.
            remember(resting, in: layout)
        }
    }

    private func forgetConnection() {
        hasReturned = false
        earlyLayers = []
        found = nil
        asked = nil
    }

    /// Without its layout, or with another revision, there is no telling which layer is which. The layout of
    /// the last keyboard stays until this one says which it runs.
    private static func flashed(_ state: CurrentLayout.State, on status: KeyboardStatus) -> Layout? {
        guard case .oryx(let id, let revision) = status.firmware, let layout = state.layout,
              layout.id.layout == id, layout.id.revision == revision
        else { return nil }
        return layout
    }

    private func layerToBringBack(active: Int, resting: Int?, first: Int, in layout: Layout) -> Int? {
        // Moved to a layer to stay, it is in use. Otherwise that layer ends, and then it is on its first one.
        let wasUsed = earlyLayers.contains { $0 != first && canRest(on: $0, in: layout) }
        if wasUsed || (active != first && active == resting) {
            hasReturned = true
            found = (layout.id.layout, remembered[layout.id.layout])
            return nil
        }
        guard active == first else { return nil }
        hasReturned = true
        guard isOn, let layer = remembered[layout.id.layout]?.index(in: layout), layer != first,
              canRest(on: layer, in: layout)
        else { return nil }
        return layer
    }

    private func remember(_ layer: Int, in layout: Layout) {
        guard let title = layout.layer(layer)?.title else { return }
        let seen = RememberedLayer(index: layer, title: title)
        if remembered[layout.id.layout] != seen { remembered[layout.id.layout] = seen }
    }

    /// The keyboard was not resting there after all: it is as if it had just connected.
    private func undoFound() {
        earlyLayers = []
        guard let found else { return }
        remembered[found.layout] = found.previous
        hasReturned = false
        self.found = nil
    }

    private func canRest(on layer: Int, in layout: Layout) -> Bool {
        layout.layer(layer) != nil && !layout.autoMouseLayers.contains(layer)
    }

    private var remembered: [String: RememberedLayer] {
        get {
            guard let data = defaults.data(forKey: Self.key) else { return [:] }
            return (try? JSONDecoder().decode([String: RememberedLayer].self, from: data)) ?? [:]
        }
        set {
            guard let data = try? JSONEncoder().encode(newValue) else { return }
            defaults.set(data, forKey: Self.key)
        }
    }
}

/// With its name, because another revision of the layout may have it in another place.
private struct RememberedLayer: Codable, Equatable {
    let index: Int
    let title: String

    /// Nil if there is no telling which one it is now: it is better not to turn on a wrong layer.
    func index(in layout: Layout) -> Int? {
        if layout.layer(index)?.title == title { return index }
        let named = layout.layers.filter { $0.title == title }
        return named.count == 1 ? named[0].index : nil
    }
}
