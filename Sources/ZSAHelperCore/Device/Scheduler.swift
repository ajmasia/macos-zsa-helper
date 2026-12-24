/// Delayed work on the main actor; tests replace it with a clock they control.
@MainActor
public protocol Scheduler {
    func schedule(after delay: Duration, _ action: @escaping @MainActor () -> Void) -> ScheduledTask
}

@MainActor
public final class ScheduledTask {
    private let onCancel: @MainActor () -> Void

    public init(onCancel: @escaping @MainActor () -> Void) {
        self.onCancel = onCancel
    }

    public func cancel() { onCancel() }
}

public struct TaskScheduler: Scheduler {
    public init() {}

    public func schedule(after delay: Duration, _ action: @escaping @MainActor () -> Void) -> ScheduledTask {
        let task = Task { @MainActor in
            try? await Task.sleep(for: delay)
            if !Task.isCancelled { action() }
        }
        return ScheduledTask { task.cancel() }
    }
}
