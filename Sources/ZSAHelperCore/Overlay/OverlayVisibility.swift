/// Decides when the overlay is visible: while it is pinned, for a moment when asked, or while a layer
/// other than the base one is active, with delays so that quick layer taps do not flash it.
@MainActor
final class OverlayVisibility {
    /// Called when `isVisible` or `isLeaving` change.
    var onChange: (@MainActor () -> Void)?

    var isVisible: Bool { isPinned || isPreviewing || isPeeking || showsLayer }
    /// Back on the base layer and about to hide: the overlay keeps what it shows until then.
    var isLeaving: Bool { hideTask != nil && !isPinned && !isPreviewing && !isPeeking }
    private(set) var isPinned = false
    private var isPeeking: Bool { peekTask != nil }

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
            guard !showsLayer, showTask == nil else { return }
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
