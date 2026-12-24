/// What the overlay shows and when, from what the keyboard reports.
@MainActor
public final class OverlayModel {
    public enum Content: Equatable, Sendable {
        /// Why there is nothing to draw.
        case message(String)
        case layer(OverlayLayer)
    }

    /// Called when `content`, `isVisible` or `isPinned` change.
    public var onChange: (@MainActor () -> Void)?

    /// It does not change while the overlay hides, so the base layer never flashes before it goes.
    public private(set) var content = Content.message("")
    public private(set) var isVisible = false
    public private(set) var isPinned = false

    private let visibility: OverlayVisibility
    private let baseLayer: BaseLayerTracker
    private var status = KeyboardStatus()
    private var layoutState = CurrentLayout.State.none

    public init(scheduler: any Scheduler = TaskScheduler()) {
        visibility = OverlayVisibility(scheduler: scheduler)
        baseLayer = BaseLayerTracker(scheduler: scheduler)
        visibility.onChange = { [weak self] in self?.refresh() }
        baseLayer.onChange = { [weak self] in self?.update() }
    }

    public func update(status: KeyboardStatus, layout: CurrentLayout.State) {
        self.status = status
        layoutState = layout
        baseLayer.autoMouseLayers = layout.layout?.autoMouseLayers ?? []
        baseLayer.oneShotLayers = layout.layout?.oneShotLayers ?? []
        if case .connected = status.link {
            baseLayer.layerChanged(to: status.layer)
        } else {
            baseLayer.reset()
        }
        update()
    }

    public func handle(_ event: KeyEvent) {
        if event.isDown {
            baseLayer.keyDown(event.key, isModifier: isModifier(event.key))
        } else {
            baseLayer.keyUp(event.key)
        }
    }

    private func isModifier(_ key: MatrixPosition) -> Bool {
        guard case .layer(let layer) = currentContent,
              let index = VoyagerGeometry.keys.firstIndex(where: { $0.matrix == key })
        else { return false }
        return layer.label(at: index).kind == .modifier
    }

    /// Keeps the overlay open, or lets it hide again.
    public func togglePin() {
        visibility.togglePin()
    }

    private func update() {
        if case .layer(let current) = currentContent, current.index != current.base {
            if baseLayer.isSettling {
                visibility.layerIsSettling()
            } else {
                visibility.layerIsActive(true)
            }
        } else {
            visibility.layerIsActive(false)
        }
        refresh()
    }

    private func refresh() {
        let newContent = visibility.isVisible && !visibility.isLeaving ? currentContent : content
        guard newContent != content || visibility.isVisible != isVisible || visibility.isPinned != isPinned
        else { return }
        content = newContent
        isPinned = visibility.isPinned
        isVisible = visibility.isVisible
        onChange?()
    }

    private var currentContent: Content {
        if let problem = StatusText.problem(status, layout: layoutState) { return .message(problem) }
        guard let layout = layoutState.layout, let first = layout.layers.first else { return .message("") }
        // Older firmware does not report the layer until it changes: it starts on the first one.
        let base = baseLayer.base ?? first.index
        return .layer(OverlayLayer(layout: layout, index: status.layer ?? base, base: base))
    }
}

/// A layer ready to be drawn.
public struct OverlayLayer: Equatable, Sendable {
    let layout: Layout
    let index: Int
    let base: Int

    public var title: String { layout.layer(index)?.title ?? "Layer \(index)" }
    /// Colour set in Oryx, e.g. `#ffffff`.
    public var color: String? { layout.layer(index)?.color }
    /// In the order of `VoyagerGeometry.keys`.
    public var labels: [KeyLabel] { VoyagerGeometry.keys.indices.map(label(at:)) }

    func label(at key: Int) -> KeyLabel { layout.label(ofKey: key, onLayer: index, base: base) }
}
