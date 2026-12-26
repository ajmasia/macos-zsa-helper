/// Finds the layer the keyboard rests on. The keyboard only reports its highest layer, not whether it
/// was turned on to stay, so the base layer is the one that is still active with no key pressed.
@MainActor
final class BaseLayerTracker {
    /// Called when `base` or `isSettling` change.
    var onChange: (@MainActor () -> Void)?

    /// With no key pressed, the active layer is about to be the base, or about to be turned off.
    var isSettling: Bool { task != nil }

    /// Nil until the keyboard rests on a layer.
    private(set) var base: Int? {
        didSet {
            if base != oldValue { isFirstBase = oldValue == nil && base != nil }
        }
    }
    /// Found before seeing the keyboard change to it, so a key pressed since earlier may be holding it.
    private var isFirstBase = false

    /// Layers that stay without being held but are never the base.
    var autoMouseLayers: Set<Int> = [] {
        didSet {
            guard autoMouseLayers != oldValue else { return }
            if let base, autoMouseLayers.contains(base) { self.base = nil }
            settle()
        }
    }

    /// Layers that may be active just for the next key.
    var oneShotLayers: Set<Int> = [] {
        didSet {
            if oneShotLayers != oldValue { settle() }
        }
    }

    /// The firmware reports a released key just before turning off the layer it held.
    private static let settleDelay: Duration = .milliseconds(40)

    private let scheduler: any Scheduler
    private var layer: Int?
    /// A key that ends a one-shot layer has been pressed since the layer was turned on.
    private var isLayerUsed = false
    /// Only the ones held right now, to know when there are none.
    private(set) var pressed: Set<MatrixPosition> = []
    private var task: ScheduledTask?

    init(scheduler: any Scheduler) {
        self.scheduler = scheduler
    }

    /// Without a layer, the keyboard is starting to report again and old key presses may be lost.
    func layerChanged(to layer: Int?) {
        guard layer != self.layer else { return }
        self.layer = layer
        isLayerUsed = false
        if layer == nil { pressed = [] }
        settle()
    }

    func keyDown(_ key: MatrixPosition, endsOneShot: Bool) {
        pressed.insert(key)
        if endsOneShot { isLayerUsed = true }
        settle()
    }

    func keyUp(_ key: MatrixPosition) {
        let wasSeen = pressed.remove(key) != nil
        // If it was the one holding the layer, it is about to be turned off.
        if !wasSeen, isFirstBase { base = nil }
        settle()
    }

    /// Another keyboard, or the same one after losing its power, starts from scratch.
    func reset() {
        layer = nil
        pressed = []
        base = nil
        settle()
    }

    private func settle() {
        let wasSettling = isSettling
        defer {
            if isSettling != wasSettling { onChange?() }
        }
        task?.cancel()
        task = nil
        guard let layer, layer != base, pressed.isEmpty, !autoMouseLayers.contains(layer),
              isLayerUsed || !oneShotLayers.contains(layer)
        else { return }
        task = scheduler.schedule(after: Self.settleDelay) { [weak self] in
            self?.task = nil
            self?.base = layer
            self?.onChange?()
        }
    }
}

extension Layout {
    var autoMouseLayers: Set<Int> { Set(navigators.compactMap(\.autoMouseLayer)) }

    var oneShotLayers: Set<Int> {
        let actions = layers.flatMap(\.keys).flatMap { [$0.tap, $0.hold, $0.doubleTap, $0.tapHold] }
        return Set(actions.compactMap { $0?.code == "OSL" ? $0?.layer : nil })
    }
}
