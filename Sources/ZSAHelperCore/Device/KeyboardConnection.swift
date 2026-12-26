/// A key going down or up.
public struct KeyEvent: Equatable, Sendable {
    public let key: MatrixPosition
    public let isDown: Bool

    public init(key: MatrixPosition, isDown: Bool) {
        self.key = key
        self.isDown = isDown
    }
}

/// Connection to a ZSA Voyager over the Oryx raw HID protocol. It pairs with the keyboard, keeps
/// its status up to date and recovers after unplugging, flashing or sleeping.
///
/// Key presses arrive on the same channel. They are passed on, never stored or logged.
@MainActor
public final class KeyboardConnection {
    /// Called after every real change of `status`.
    public var onChange: (@MainActor (KeyboardStatus) -> Void)?

    /// Called when a key goes down or up.
    public var onKey: (@MainActor (KeyEvent) -> Void)?

    public private(set) var status = KeyboardStatus() {
        didSet {
            if status != oldValue { onChange?(status) }
        }
    }

    /// Delays between attempts to open a keyboard that fails; the last one repeats.
    private static let retryDelays: [Duration] = [.seconds(1), .seconds(2), .seconds(5), .seconds(10)]
    /// Another app may keep the keyboard for hours: the delay stays short to notice its release.
    private static let inUseRetryDelay: Duration = .seconds(2)
    /// When another app takes the keyboard, reports just stop and only sending fails.
    private static let checkInterval: Duration = .seconds(3)
    /// USB needs a moment after waking up before the keyboard accepts reports again.
    private static let wakeDelay: Duration = .milliseconds(1500)
    /// The interfaces of a keyboard appear one by one, and the Oryx one may not be the first.
    private static let interfaceDelay: Duration = .seconds(1)
    /// Firmware that has not answered by then does not speak the Oryx protocol.
    private static let answerTimeout: Duration = .seconds(3)

    private let transport: any HIDTransport
    private let scheduler: any Scheduler
    private var attached: [HIDDeviceInfo] = []
    private var active: HIDDeviceInfo?
    private var failedAttempts = 0
    private var retryTask: ScheduledTask?
    private var wakeTask: ScheduledTask?
    private var answerTask: ScheduledTask?
    private var checkTask: ScheduledTask?
    private var interfaceTask: ScheduledTask?

    public init(transport: any HIDTransport, scheduler: any Scheduler = TaskScheduler()) {
        self.transport = transport
        self.scheduler = scheduler
    }

    public func start() {
        guard status.link == .stopped else { return }
        status = KeyboardStatus(link: .searching)
        transport.onEvent = { [weak self] in self?.handle($0) }
        transport.start()
    }

    public func stop() {
        guard status.link != .stopped else { return }
        disconnect()
        cancel(&retryTask)
        cancel(&wakeTask)
        cancel(&interfaceTask)
        transport.onEvent = nil
        transport.stop()
        attached = []
        status = KeyboardStatus()
    }

    /// Turns a layer on to stay. The keyboard answers with its active layer.
    public func moveToLayer(_ layer: Int) {
        guard let active, let layer = UInt8(exactly: layer) else { return }
        do throws(HIDTransportError) {
            try transport.send(OryxCommand.moveToLayer(layer).report, to: active.id)
        } catch {
            retryLater(active, after: error)
        }
    }

    private func handle(_ event: HIDTransportEvent) {
        switch event {
        case .attached(let device):
            attached.removeAll { $0.id == device.id }
            attached.append(device)
            failedAttempts = 0
            connect()
        case .detached(let id):
            attached.removeAll { $0.id == id }
            if active?.id == id {
                disconnect()
                status = KeyboardStatus(link: .searching)
            }
            connect()
        case .report(let bytes, let id):
            if active?.id == id { handle(OryxEvent(report: bytes)) }
        case .systemDidWake:
            cancel(&wakeTask)
            wakeTask = scheduler.schedule(after: Self.wakeDelay) { [weak self] in self?.recoverFromSleep() }
        }
    }

    private func handle(_ event: OryxEvent) {
        switch event {
        case .firmware(let firmware):
            cancel(&answerTask)
            failedAttempts = 0
            status.firmware = firmware
        case .protocolVersion(let version):
            status.protocolVersion = version
        case .layer(let layer):
            status.layer = layer
        case .keyDown(let row, let column):
            onKey?(KeyEvent(key: MatrixPosition(row: row, column: column), isDown: true))
        case .keyUp(let row, let column):
            onKey?(KeyEvent(key: MatrixPosition(row: row, column: column), isDown: false))
        case .pairingSuccess, .error, .unknown:
            break
        }
    }

    private func connect() {
        guard active == nil else { return }
        cancel(&retryTask)
        cancel(&interfaceTask)

        // The newest one: an unplugged keyboard may linger here if its removal is never notified.
        guard let device = attached.last(where: { $0.isVoyager && $0.speaksOryx }) else {
            return explainMissingInterface()
        }
        do throws(HIDTransportError) {
            try transport.open(device.id)
            active = device
            status = KeyboardStatus(link: .connected(name: device.name))
            try startTalking(to: device)
            scheduleCheck()
        } catch {
            retryLater(device, after: error)
        }
    }

    /// There is no Voyager to talk to: says why.
    private func explainMissingInterface() {
        if let voyager = attached.last(where: \.isVoyager) {
            status = KeyboardStatus(link: .searching)
            interfaceTask = scheduler.schedule(after: Self.interfaceDelay) { [weak self] in
                self?.status = KeyboardStatus(link: .connected(name: voyager.name), firmware: .silent)
            }
        } else if let other = attached.first {
            status = KeyboardStatus(link: .unsupported(name: other.name))
        } else {
            status = KeyboardStatus(link: .searching)
        }
    }

    /// Asks for the versions and pairs, so the keyboard starts reporting its layers.
    private func startTalking(to device: HIDDeviceInfo) throws(HIDTransportError) {
        for command in [OryxCommand.protocolVersion, .firmwareVersion, .pair] {
            try transport.send(command.report, to: device.id)
        }
        guard status.firmware == nil else { return }
        cancel(&answerTask)
        answerTask = scheduler.schedule(after: Self.answerTimeout) { [weak self] in
            self?.status.firmware = .silent
        }
    }

    private func scheduleCheck() {
        checkTask = scheduler.schedule(after: Self.checkInterval) { [weak self] in self?.checkStillOurs() }
    }

    private func checkStillOurs() {
        guard let active else { return }
        do throws(HIDTransportError) {
            // Pairing is harmless when it is still in place. The firmware drops it in silence when one of
            // its reports cannot be sent, and layer changes would stop arriving.
            try transport.send(OryxCommand.pair.report, to: active.id)
            if status.firmware == nil || status.firmware == .silent {
                try transport.send(OryxCommand.firmwareVersion.report, to: active.id)
            }
            scheduleCheck()
        } catch {
            retryLater(active, after: error)
        }
    }

    private func retryLater(_ device: HIDDeviceInfo, after error: HIDTransportError) {
        disconnect()
        status = KeyboardStatus(link: .unavailable(name: device.name, reason: error))
        let delay: Duration
        if error == .inUse {
            delay = Self.inUseRetryDelay
        } else {
            delay = Self.retryDelays[min(failedAttempts, Self.retryDelays.count - 1)]
            failedAttempts += 1
        }
        cancel(&retryTask)
        retryTask = scheduler.schedule(after: delay) { [weak self] in self?.connect() }
    }

    /// The firmware drops the pairing when it cannot send a report, for example while the USB bus
    /// sleeps, and the keyboard may stay attached all along. So pair again.
    private func recoverFromSleep() {
        wakeTask = nil
        guard let active else { return connect() }
        status.layer = nil
        do throws(HIDTransportError) {
            try startTalking(to: active)
        } catch {
            retryLater(active, after: error)
        }
    }

    private func disconnect() {
        cancel(&answerTask)
        cancel(&checkTask)
        if let active { transport.close(active.id) }
        active = nil
    }

    private func cancel(_ task: inout ScheduledTask?) {
        task?.cancel()
        task = nil
    }
}
