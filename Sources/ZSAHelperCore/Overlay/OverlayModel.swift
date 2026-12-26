/// What the overlay shows and when, from what the keyboard reports.
@MainActor
public final class OverlayModel {
    public enum Content: Equatable, Sendable {
        /// Why there is nothing to draw.
        case message(String)
        case layer(OverlayLayer)
    }

    public enum Preview: Sendable {
        case settingsWindow, menuBarPanel
    }

    /// Called when anything below changes.
    public var onChange: (@MainActor () -> Void)?

    /// Asked for on each key press: what is typed in a password field does not light up.
    public var isTypingPassword: @MainActor () -> Bool = { false }

    /// Whether macOS is taking a screenshot. Only asked for after pressing a key that takes one.
    public var isTakingScreenshot: @MainActor () -> Bool = { false }

    /// It does not change while the overlay hides, so the base layer never flashes before it goes.
    public private(set) var content = Content.message("")
    /// The keys to light up, as indexes of `VoyagerGeometry.keys`. Only while the overlay is visible.
    public private(set) var pressedKeys: Set<Int> = []
    public private(set) var isVisible = false
    public private(set) var isPinned = false
    /// Hidden for a screenshot: fading out would still be in it.
    public private(set) var hidesAtOnce = false

    /// Where the look of the overlay is being changed. It shows until there is none left.
    private var previews: Set<Preview> = [] {
        didSet { visibility.isPreviewing = !previews.isEmpty }
    }

    public var settings = Settings() {
        didSet {
            guard settings != oldValue else { return }
            visibility.showDelay = .milliseconds(settings.showDelay)
            visibility.hideDelay = .milliseconds(settings.hideDelay)
            update()
        }
    }

    /// The layer the keyboard rests on, or the one chosen in the settings. Nil without a layout.
    public private(set) var currentBase: Int?
    /// The layer the keyboard was last seen resting on, whatever the settings say. Nil until it does.
    public private(set) var restingLayer: Int?

    private let visibility: OverlayVisibility
    private let baseLayer: BaseLayerTracker
    private var peekedLayer: Int?
    /// The active layer when a screenshot was taken, until it changes.
    private var capturedLayer: Int?

    /// A key that takes a screenshot either when tapped or when held, still not known which.
    private struct UndecidedKey {
        let key: MatrixPosition
        let layer: Int
        let takesItWhenTapped: Bool
        let task: ScheduledTask
    }

    /// Another key, or the layer it turns on, means that it is being held for something else.
    private var undecidedKey: UndecidedKey? {
        didSet { oldValue?.task.cancel() }
    }

    /// How long the firmware waits to take a key as held, unless changed in Oryx.
    private static let tappingTerm: Duration = .milliseconds(200)

    private let scheduler: any Scheduler
    private var status = KeyboardStatus()
    private var layoutState = CurrentLayout.State.none

    public init(scheduler: any Scheduler = TaskScheduler()) {
        self.scheduler = scheduler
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
            baseLayer.keyDown(event.key, endsOneShot: endsOneShot(event.key))
            peek(with: event.key)
            screenshotKeyDown(event.key)
        } else {
            baseLayer.keyUp(event.key)
            screenshotKeyUp(event.key)
        }
        refresh()
    }

    /// Shows the active layer for a moment if it does not show on its own.
    private func peek(with key: MatrixPosition) {
        guard case .layer(let layer) = currentContent, layer.index != layer.base, !showsOnItsOwn(layer),
              let chosen = settings.peekKey(in: layer.layout.id), VoyagerGeometry.keys[chosen].matrix == key
        else { return }
        peekedLayer = layer.index
        visibility.peek(for: .seconds(settings.peekTime))
    }

    private func screenshotKeyDown(_ key: MatrixPosition) {
        undecidedKey = nil
        guard settings.hidesForScreenshots, case .layer(let layer) = currentContent,
              let index = VoyagerGeometry.index(of: key),
              let use = layer.layout.screenshot(with: index, onLayer: layer.index, base: layer.base)
        else { return }
        if use == .press { return hideForScreenshot() }
        let task = scheduler.schedule(after: Self.tappingTerm) { [weak self] in
            self?.undecidedKey = nil
            if use == .hold { self?.hideForScreenshot() }
        }
        undecidedKey = UndecidedKey(key: key, layer: layer.index, takesItWhenTapped: use == .tap, task: task)
    }

    private func screenshotKeyUp(_ key: MatrixPosition) {
        guard let undecidedKey, undecidedKey.key == key else { return }
        self.undecidedKey = nil
        if undecidedKey.takesItWhenTapped { hideForScreenshot() }
    }

    private func hideForScreenshot() {
        capturedLayer = activeLayer
        visibility.hideForScreenshot { [weak self] in self?.isTakingScreenshot() ?? false }
    }

    private func endsOneShot(_ key: MatrixPosition) -> Bool {
        guard case .layer(let layer) = currentContent,
              let index = VoyagerGeometry.index(of: key)
        else { return true }
        return !layer.layout.waitsForNextKey(index, onLayer: layer.index, base: layer.base)
    }

    /// Keeps the overlay open, or lets it hide again.
    public func togglePin() {
        visibility.togglePin()
    }

    public func preview(_ isChanging: Bool, from place: Preview) {
        if isChanging {
            previews.insert(place)
        } else {
            previews.remove(place)
        }
    }

    private func update() {
        if let peekedLayer, !isActive(peekedLayer) {
            self.peekedLayer = nil
            visibility.stopPeeking()
        }
        // Back on the base layer, the one before was let go first, and the key goes on.
        if let undecidedKey, !isOnBaseLayer, undecidedKey.layer != activeLayer { self.undecidedKey = nil }
        if let capturedLayer, capturedLayer != activeLayer {
            self.capturedLayer = nil
            visibility.layerChanged()
        }
        if case .layer(let current) = currentContent, showsOnItsOwn(current) {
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

    private var activeLayer: Int? {
        if case .layer(let layer) = currentContent { layer.index } else { nil }
    }

    private var isOnBaseLayer: Bool {
        if case .layer(let layer) = currentContent { layer.index == layer.base } else { false }
    }

    /// Whether the keyboard is on a layer that is not the one it rests on.
    private func isActive(_ index: Int) -> Bool {
        guard case .layer(let layer) = currentContent else { return false }
        return layer.index == index && layer.index != layer.base
    }

    private func showsOnItsOwn(_ layer: OverlayLayer) -> Bool {
        settings.showsAutomatically && layer.index != layer.base && !settings.isQuiet(layer.index, in: layer.layout.id)
    }

    private func refresh() {
        let newContent = visibility.isVisible && !visibility.isLeaving ? currentContent : content
        let newBase: Int? = if case .layer(let layer) = currentContent { layer.base } else { nil }
        let newPressed = visibility.isVisible && settings.lightsUpPressedKeys && !isTypingPassword()
            ? Set(baseLayer.pressed.compactMap(VoyagerGeometry.index)) : []
        guard newContent != content || visibility.isVisible != isVisible || visibility.isPinned != isPinned
                || visibility.isTakingScreenshot != hidesAtOnce
                || newBase != currentBase || newPressed != pressedKeys || restingLayer != baseLayer.base
        else { return }
        content = newContent
        pressedKeys = newPressed
        currentBase = newBase
        restingLayer = baseLayer.base
        isPinned = visibility.isPinned
        hidesAtOnce = visibility.isTakingScreenshot
        isVisible = visibility.isVisible
        onChange?()
    }

    private var currentContent: Content {
        if let problem = StatusText.problem(status, layout: layoutState) { return .message(problem) }
        guard let layout = layoutState.layout, let first = layout.layers.first else { return .message("") }
        // Older firmware does not report the layer until it changes: it starts on the first one.
        let base = settings.baseLayer(of: layout) ?? baseLayer.base ?? first.index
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
    public var labels: [KeyLabel] {
        VoyagerGeometry.keys.indices.map { layout.label(ofKey: $0, onLayer: index, base: base) }
    }
    public var navigators: [Layout.Navigator] { layout.navigators }
    /// Whether the module turned this layer on.
    public func isActive(_ navigator: Layout.Navigator) -> Bool { navigator.autoMouseLayer == index }
}
