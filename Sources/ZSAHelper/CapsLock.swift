import AppKit

/// Follows Caps Lock. macOS only tells about it to apps allowed to monitor what is typed, so it is asked
/// for from time to time, and only while it is needed.
@MainActor
final class CapsLock {
    private static let interval: TimeInterval = 0.1

    var onChange: ((Bool) -> Void)?

    var isFollowed = false {
        didSet {
            guard isFollowed != oldValue else { return }
            timer?.invalidate()
            timer = isFollowed ? makeTimer() : nil
            if isFollowed { check() }
        }
    }

    private var isOn = false {
        didSet {
            if isOn != oldValue { onChange?(isOn) }
        }
    }

    private var timer: Timer?

    private func makeTimer() -> Timer {
        let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer.tolerance = Self.interval / 2
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    private func check() {
        isOn = NSEvent.modifierFlags.contains(.capsLock)
    }
}
