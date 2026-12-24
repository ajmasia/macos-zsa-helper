/// Finds the layer the keyboard rests on. The keyboard only reports its highest layer, not whether it
/// was turned on to stay, so the base layer is the one that is still active with no key pressed.
@MainActor
final class BaseLayerTracker {
    /// Called when `base` or `isSettling` change.
    var onChange: (@MainActor () -> Void)?

    /// With no key pressed, the active layer is about to be the base, or about to be turned off.
    var isSettling: Bool { task != nil }

    /// Nil until the keyboard rests on a layer.
    private(set) var base: Int?

    /// Layers that stay without being held but are never the base, such as the auto-mouse one.
    var temporaryLayers: Set<Int> = [] {
        didSet {
            guard temporaryLayers != oldValue else { return }
            if let base, temporaryLayers.contains(base) { self.base = nil }
            settle()
        }
    }

    /// The firmware reports a released key just before turning off the layer it held.
    private static let settleDelay: Duration = .milliseconds(40)

    private let scheduler: any Scheduler
    private var layer: Int?
    /// Only the ones held right now, to know when there are none.
    private var pressed: Set<MatrixPosition> = []
    private var task: ScheduledTask?

    init(scheduler: any Scheduler) {
        self.scheduler = scheduler
    }

    /// Without a layer, the keyboard is starting to report again and old key presses may be lost.
    func layerChanged(to layer: Int?) {
        guard layer != self.layer else { return }
        self.layer = layer
        if layer == nil { pressed = [] }
        settle()
    }

    func keyDown(_ key: MatrixPosition) {
        pressed.insert(key)
        settle()
    }

    func keyUp(_ key: MatrixPosition) {
        pressed.remove(key)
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
        guard let layer, layer != base, pressed.isEmpty, !temporaryLayers.contains(layer) else { return }
        task = scheduler.schedule(after: Self.settleDelay) { [weak self] in
            self?.task = nil
            self?.base = layer
            self?.onChange?()
        }
    }
}

extension Layout {
    /// The auto-mouse layers, and the ones only reached for the next key press.
    var temporaryLayers: Set<Int> {
        let actions = layers.flatMap(\.keys).flatMap { [$0.tap, $0.hold, $0.doubleTap, $0.tapHold] }.compactMap(\.self)
        func targets(_ codes: Set<String>) -> [Int] {
            actions.filter { codes.contains($0.code) }.compactMap(\.layer)
        }
        return Set(targets(["OSL"])).subtracting(targets(["TG", "TO", "TT", "DF"]))
            .union(navigators.compactMap(\.autoMouseLayer))
    }
}
