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
    private let defaults: UserDefaults
    /// The keyboard has already been brought back to its layer, or did not need it.
    private var hasReturned = false
    /// Layers it rested on before its layout was known, which may be the ones of a Navigator.
    private var earlyLayers: Set<Int> = []
    /// The layer asked for, until the keyboard leaves its first one.
    private var asked: Int?

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// - Parameter resting: the layer the keyboard was seen resting on. Nil until it does.
    public func update(status: KeyboardStatus, layout: CurrentLayout.State, resting: Int?) {
        guard case .connected = status.link else {
            hasReturned = false
            earlyLayers = []
            asked = nil
            return
        }
        // Without its layout there is no telling which layers are the ones of a Navigator. The layout of
        // the last keyboard stays until this one says which it runs.
        guard case .oryx(let id, _) = status.firmware, let active = status.layer,
              let layout = layout.layout, layout.id.layout == id, let first = layout.layers.first?.index
        else {
            if let resting { earlyLayers.insert(resting) }
            return
        }
        if active != first { asked = nil }
        // Moved to a layer to stay, it is in use. Otherwise that layer ends, and then it is on its first one.
        let wasUsed = earlyLayers.contains { $0 != first && canRest(on: $0, in: layout) }
        if wasUsed || (active != first && active == resting) { hasReturned = true }
        if !hasReturned, active == first {
            hasReturned = true
            if isOn, let layer = remembered[id]?.index(in: layout), layer != first, canRest(on: layer, in: layout) {
                asked = layer
                // It may fail at once and call this again: nothing here is up to date after it.
                onReturn?(layer)
                return
            }
        }
        // Until the keyboard answers it rests on its first layer, which is not what the user chose.
        guard asked == nil, let resting, resting == active, let title = layout.layer(resting)?.title else { return }
        let seen = RememberedLayer(index: resting, title: title)
        if remembered[id] != seen { remembered[id] = seen }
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
