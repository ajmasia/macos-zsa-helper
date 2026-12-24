import AppKit
import IOKit.hid
import ZSAHelperCore

/// Talks to ZSA keyboards through IOKit. Only the raw HID interface is matched here, never the
/// one that types, so macOS does not ask for the Input Monitoring permission.
@MainActor
final class IOKitTransport: HIDTransport {
    private static let zsaVendorID = 0x3297
    private static let rawHIDUsagePage = 0xFF60
    private static let rawHIDUsage = 0x61

    var onEvent: (@MainActor (HIDTransportEvent) -> Void)?

    private final class Device {
        let hid: IOHIDDevice
        /// IOKit writes every report here, so it must outlive the registered callback.
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: OryxReport.size)

        init(_ hid: IOHIDDevice) { self.hid = hid }
        deinit { buffer.deallocate() }
    }

    private var manager: IOHIDManager?
    private var devices: [HIDDeviceInfo.ID: Device] = [:]
    private var lastID: HIDDeviceInfo.ID = 0
    private let typingInterfaces = TypingInterfaceWatcher(vendorID: IOKitTransport.zsaVendorID)
    private var typingIDs: [UInt64: HIDDeviceInfo.ID] = [:]
    private var wakeObserver: (any NSObjectProtocol)?

    /// The transport must stay alive between `start()` and `stop()`: IOKit keeps a plain pointer to it.
    private var context: UnsafeMutableRawPointer { Unmanaged.passUnretained(self).toOpaque() }

    func start() {
        guard manager == nil else { return }
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        self.manager = manager
        IOHIDManagerSetDeviceMatching(manager, [
            kIOHIDVendorIDKey: Self.zsaVendorID,
            kIOHIDDeviceUsagePageKey: Self.rawHIDUsagePage,
            kIOHIDDeviceUsageKey: Self.rawHIDUsage,
        ] as CFDictionary)
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, _, _, device in
            IOKitTransport.onMain(context) { $0.attached(device) }
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { context, _, _, device in
            IOKitTransport.onMain(context) { $0.detached(device) }
        }, context)
        // This also schedules the devices it finds, so their reports and removal arrive here too.
        // Common modes keep events coming while the menu is open.
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)

        typingInterfaces.onAttach = { [weak self] in self?.typingAttached($0) }
        typingInterfaces.onDetach = { [weak self] in self?.typingDetached($0) }
        typingInterfaces.start()

        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.onEvent?(.systemDidWake) }
        }
    }

    func stop() {
        guard let manager else { return }
        IOHIDManagerRegisterDeviceMatchingCallback(manager, nil, nil)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, nil, nil)
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        self.manager = nil
        devices = [:]
        typingInterfaces.stop()
        typingIDs = [:]
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        wakeObserver = nil
    }

    func open(_ id: HIDDeviceInfo.ID) throws(HIDTransportError) {
        guard let device = devices[id] else { throw .failed("The keyboard is gone") }
        try check(IOHIDDeviceOpen(device.hid, IOOptionBits(kIOHIDOptionsTypeNone)))
        let size = OryxReport.size
        let onReport: IOHIDReportCallback = { context, _, sender, _, _, bytes, count in
            guard let sender else { return }
            let device = Unmanaged<IOHIDDevice>.fromOpaque(sender).takeUnretainedValue()
            let report = Array(UnsafeBufferPointer(start: bytes, count: count))
            IOKitTransport.onMain(context) { $0.received(report, from: device) }
        }
        IOHIDDeviceRegisterInputReportCallback(device.hid, device.buffer, size, onReport, context)
    }

    func send(_ report: [UInt8], to id: HIDDeviceInfo.ID) throws(HIDTransportError) {
        guard let device = devices[id] else { throw .failed("The keyboard is gone") }
        try check(IOHIDDeviceSetReport(device.hid, kIOHIDReportTypeOutput, 0, report, report.count))
    }

    func close(_ id: HIDDeviceInfo.ID) {
        guard let device = devices[id] else { return }
        IOHIDDeviceRegisterInputReportCallback(device.hid, device.buffer, OryxReport.size, nil, nil)
        IOHIDDeviceClose(device.hid, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    private func attached(_ hid: IOHIDDevice) {
        lastID += 1
        let id = lastID
        devices[id] = Device(hid)
        onEvent?(.attached(HIDDeviceInfo(
            id: id,
            name: IOHIDDeviceGetProperty(hid, kIOHIDProductKey as CFString) as? String ?? "ZSA keyboard",
            productID: IOHIDDeviceGetProperty(hid, kIOHIDProductIDKey as CFString) as? Int ?? 0
        )))
    }

    private func detached(_ hid: IOHIDDevice) {
        guard let id = id(of: hid) else { return }
        onEvent?(.detached(id))
        devices[id] = nil
    }

    private func typingAttached(_ keyboard: TypingInterfaceWatcher.Keyboard) {
        lastID += 1
        typingIDs[keyboard.registryID] = lastID
        onEvent?(.attached(HIDDeviceInfo(
            id: lastID, name: keyboard.name, productID: keyboard.productID, speaksOryx: false
        )))
    }

    private func typingDetached(_ registryID: UInt64) {
        guard let id = typingIDs.removeValue(forKey: registryID) else { return }
        onEvent?(.detached(id))
    }

    private func received(_ report: [UInt8], from hid: IOHIDDevice) {
        guard let id = id(of: hid) else { return }
        onEvent?(.report(report, from: id))
    }

    /// Compares the objects: the system may no longer know a keyboard that was just unplugged.
    private func id(of hid: IOHIDDevice) -> HIDDeviceInfo.ID? {
        devices.first { CFEqual($0.value.hid, hid) }?.key
    }

    private func check(_ result: IOReturn) throws(HIDTransportError) {
        switch result {
        case kIOReturnSuccess: return
        case kIOReturnNotPermitted: throw .notPermitted
        case kIOReturnExclusiveAccess: throw .inUse
        default: throw .failed(String(format: "IOKit error 0x%08x", UInt32(bitPattern: result)))
        }
    }

    /// IOKit calls back on the main run loop, where the manager and the devices are scheduled.
    private nonisolated static func onMain(
        _ context: UnsafeMutableRawPointer?,
        _ body: @MainActor (IOKitTransport) -> Void
    ) {
        guard let context else { return }
        nonisolated(unsafe) let pointer = context
        MainActor.assumeIsolated {
            body(Unmanaged<IOKitTransport>.fromOpaque(pointer).takeUnretainedValue())
        }
    }
}
