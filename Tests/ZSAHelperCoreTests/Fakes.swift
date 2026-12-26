import Foundation
@testable import ZSAHelperCore

/// Runs scheduled work when the test advances the time.
@MainActor
final class ManualScheduler: Scheduler {
    private struct Entry {
        let id: Int
        let due: Duration
        let action: @MainActor () -> Void
    }

    private var entries: [Entry] = []
    private var now: Duration = .zero
    private var nextID = 0

    var pendingCount: Int { entries.count }

    func schedule(after delay: Duration, _ action: @escaping @MainActor () -> Void) -> ScheduledTask {
        nextID += 1
        let id = nextID
        entries.append(Entry(id: id, due: now + delay, action: action))
        return ScheduledTask { [weak self] in self?.entries.removeAll { $0.id == id } }
    }

    func advance(by duration: Duration) {
        let end = now + duration
        while let next = entries.filter({ $0.due <= end }).min(by: { ($0.due, $0.id) < ($1.due, $1.id) }) {
            entries.removeAll { $0.id == next.id }
            now = next.due
            next.action()
        }
        now = end
    }
}

/// A HID system whose keyboards and reports are driven by the test.
@MainActor
final class FakeTransport: HIDTransport {
    var onEvent: (@MainActor (HIDTransportEvent) -> Void)?
    var openError: HIDTransportError?
    var sendError: HIDTransportError?
    private(set) var running = false
    private(set) var opened: [HIDDeviceInfo.ID] = []
    private(set) var closed: [HIDDeviceInfo.ID] = []
    private(set) var sent: [[UInt8]] = []

    func start() { running = true }
    func stop() { running = false }

    func open(_ id: HIDDeviceInfo.ID) throws(HIDTransportError) {
        if let openError { throw openError }
        opened.append(id)
    }

    func send(_ report: [UInt8], to id: HIDDeviceInfo.ID) throws(HIDTransportError) {
        if let sendError { throw sendError }
        sent.append(report)
    }

    func close(_ id: HIDDeviceInfo.ID) { closed.append(id) }

    func attach(_ device: HIDDeviceInfo) { onEvent?(.attached(device)) }
    func detach(_ device: HIDDeviceInfo) { onEvent?(.detached(device.id)) }
    func receive(_ bytes: [UInt8], from device: HIDDeviceInfo) { onEvent?(.report(bytes, from: device.id)) }
    func wake() { onEvent?(.systemDidWake) }
}

extension HIDDeviceInfo {
    static let voyager = HIDDeviceInfo(id: 1, name: "Voyager", productID: 0x1977)
    static let secondVoyager = HIDDeviceInfo(id: 2, name: "Voyager", productID: 0x1977)
    /// The interface that types; it is never opened.
    static let voyagerTyping = HIDDeviceInfo(id: 4, name: "Voyager", productID: 0x1977, speaksOryx: false)
    static let moonlander = HIDDeviceInfo(id: 3, name: "Moonlander", productID: 0x1969)
}

/// Preferences that leave nothing on the disk.
final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]
    /// The ones saved under other identifiers.
    var domains: [String: [String: Any]] = [:]

    override func persistentDomain(forName name: String) -> [String: Any]? { domains[name] }
    override func removePersistentDomain(forName name: String) { domains[name] = nil }
    override func object(forKey key: String) -> Any? { values[key] }
    override func data(forKey key: String) -> Data? { values[key] as? Data }
    override func dictionary(forKey key: String) -> [String: Any]? { values[key] as? [String: Any] }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
}
