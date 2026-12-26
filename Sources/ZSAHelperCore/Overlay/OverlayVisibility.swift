/// Decides when the overlay is visible: while it is pinned, for a moment when asked, or while a layer
/// other than the base one is active, with delays so that quick layer taps do not flash it.
@MainActor
final class OverlayVisibility {
    /// Called when `isVisible` or `isLeaving` change.
    var onChange: (@MainActor () -> Void)?

    var isVisible: Bool { !isTakingScreenshot && (isPinned || isPreviewing || isPeeking || showsLayer) }
    /// Back on the base layer and about to hide: the overlay keeps what it shows until then.
    var isLeaving: Bool { hideTask != nil && !isPinned && !isPreviewing && !isPeeking }
    private(set) var isPinned = false
    private var isPeeking: Bool { peekTask != nil }
    /// Nothing shows until the screenshot is done.
    private(set) var isTakingScreenshot = false

    /// Shown while its look is being changed.
    var isPreviewing = false {
        didSet {
            if isPreviewing != oldValue { onChange?() }
        }
    }

    var showDelay: Duration = .milliseconds(150)
    var hideDelay: Duration = .milliseconds(300)

    private let scheduler: any Scheduler
    private var showsLayer = false
    private var showTask: ScheduledTask?
    private var hideTask: ScheduledTask?
    private var peekTask: ScheduledTask?
    private var screenshotTask: ScheduledTask?
    /// The layer has been hidden for a screenshot, and does not show again.
    private var isLayerDismissed = false

    private static let screenshotCheck: Duration = .milliseconds(200)
    /// How many checks macOS has to start taking the screenshot. Some are over before being seen.
    private static let checksUntilScreenshot = 6
    /// A minute. The overlay must come back even if macOS never seems to finish.
    private static let maximumChecks = 300

    init(scheduler: any Scheduler) {
        self.scheduler = scheduler
    }

    func togglePin() {
        isPinned.toggle()
        stopPeeking()
        onChange?()
    }

    /// Shows the overlay for a while, counted again from now if it was already showing for this.
    func peek(for time: Duration) {
        peekTask?.cancel()
        peekTask = scheduler.schedule(after: time) { [weak self] in
            self?.peekTask = nil
            self?.onChange?()
        }
        onChange?()
    }

    /// Without calling `onChange`.
    func stopPeeking() {
        peekTask?.cancel()
        peekTask = nil
    }

    /// Hides everything at once until the screenshot is done, and the active layer until it changes.
    func hideForScreenshot(while isTaking: @escaping @MainActor () -> Bool) {
        layerIsSettling()
        hideTask?.cancel()
        hideTask = nil
        showsLayer = false
        isLayerDismissed = true
        stopPeeking()
        isTakingScreenshot = true
        waitForScreenshot(checks: Self.checksUntilScreenshot, maximum: Self.maximumChecks, while: isTaking)
        onChange?()
    }

    /// Without calling `onChange`.
    func layerChanged() {
        isLayerDismissed = false
    }

    private func waitForScreenshot(
        checks: Int, maximum: Int, while isTaking: @escaping @MainActor () -> Bool
    ) {
        screenshotTask?.cancel()
        screenshotTask = scheduler.schedule(after: Self.screenshotCheck) { [weak self] in
            guard let self else { return }
            // Once seen, it is over as soon as it is not.
            let left = isTaking() ? 1 : checks - 1
            if left > 0, maximum > 1 {
                waitForScreenshot(checks: left, maximum: maximum - 1, while: isTaking)
            } else {
                screenshotTask = nil
                // A layer about to hide is not worth showing again.
                if hideTask != nil {
                    hideTask?.cancel()
                    hideTask = nil
                    showsLayer = false
                }
                isTakingScreenshot = false
                onChange?()
            }
        }
    }

    /// The active layer may be about to become the base one: too soon to show it.
    func layerIsSettling() {
        showTask?.cancel()
        showTask = nil
    }

    /// Whether a layer other than the base one is active.
    func layerIsActive(_ isActive: Bool) {
        if isActive {
            hideTask?.cancel()
            hideTask = nil
            guard !showsLayer, !isLayerDismissed, showTask == nil else { return }
            showTask = scheduler.schedule(after: showDelay) { [weak self] in
                self?.showTask = nil
                self?.showsLayer = true
                self?.onChange?()
            }
        } else {
            showTask?.cancel()
            showTask = nil
            guard showsLayer, hideTask == nil else { return }
            hideTask = scheduler.schedule(after: hideDelay) { [weak self] in
                self?.hideTask = nil
                self?.showsLayer = false
                self?.onChange?()
            }
        }
    }
}
