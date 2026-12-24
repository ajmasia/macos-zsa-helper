import Foundation

/// The name of the active layer for the menu bar. Quick layer taps do not reach it, since each change
/// moves the icons next to it.
@MainActor
public final class ActiveLayerName {
    /// Called when `name` changes.
    public var onChange: (@MainActor () -> Void)?

    /// Nil when there is no layer to name.
    public private(set) var name: String? {
        didSet {
            if name != oldValue { onChange?() }
        }
    }

    private static let delay: Duration = .milliseconds(150)
    private static let maximumLength = 12

    private let scheduler: any Scheduler
    private var next: String?
    private var task: ScheduledTask?

    public init(scheduler: any Scheduler = TaskScheduler()) {
        self.scheduler = scheduler
    }

    /// - Parameter base: named instead of the active layer when that one is quiet.
    public func update(status: KeyboardStatus, layout: CurrentLayout.State, base: Int?, settings: Settings) {
        let new = Self.name(for: status, layout: layout, base: base, settings: settings)
        guard new != next else { return }
        next = new
        task?.cancel()
        task = nil
        guard let new, name != nil else {
            name = new
            return
        }
        task = scheduler.schedule(after: Self.delay) { [weak self] in
            self?.task = nil
            self?.name = new
        }
    }

    private static func name(
        for status: KeyboardStatus, layout: CurrentLayout.State, base: Int?, settings: Settings
    ) -> String? {
        guard case .connected = status.link, case .oryx = status.firmware, let active = status.layer,
              let layout = layout.layout
        else { return nil }
        let layer = settings.isQuiet(active, in: layout.id) ? base ?? active : active
        guard let title = layout.layer(layer)?.title else { return nil }
        guard title.count > maximumLength else { return title }
        return title.prefix(maximumLength - 1).trimmingCharacters(in: .whitespaces) + "…"
    }
}
