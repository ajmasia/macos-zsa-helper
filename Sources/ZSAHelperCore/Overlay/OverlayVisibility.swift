/// Decides when the overlay is visible: while it is pinned, or while a layer other than the base one
/// is active, with delays so that quick layer taps do not flash it.
@MainActor
final class OverlayVisibility {
    /// Called when `isVisible` or `isLeaving` change.
    var onChange: (@MainActor () -> Void)?

    var isVisible: Bool { isPinned || isPreviewing || showsLayer }
    /// Back on the base layer and about to hide: the overlay keeps what it shows until then.
    var isLeaving: Bool { hideTask != nil && !isPinned && !isPreviewing }
    private(set) var isPinned = false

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

    init(scheduler: any Scheduler) {
        self.scheduler = scheduler
    }

    func togglePin() {
        isPinned.toggle()
        onChange?()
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
