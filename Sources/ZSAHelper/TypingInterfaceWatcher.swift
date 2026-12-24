import Foundation
import IOKit
import IOKit.hid

/// Notices the interface ZSA keyboards type with, which is there whatever their firmware.
///
/// It only reads the system's device registry. Matching this interface with an `IOHIDManager` would
/// open it, and macOS would ask for the Input Monitoring permission.
@MainActor
final class TypingInterfaceWatcher {
    struct Keyboard {
        let registryID: UInt64
        let name: String
        let productID: Int
    }

    var onAttach: ((Keyboard) -> Void)?
    var onDetach: ((_ registryID: UInt64) -> Void)?

    private let vendorID: Int
    private var port: IONotificationPortRef?
    private var iterators: [io_iterator_t] = []

    init(vendorID: Int) {
        self.vendorID = vendorID
    }

    /// The watcher must stay alive until `stop()`: IOKit keeps a plain pointer to it.
    func start() {
        guard port == nil, let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        self.port = port
        let source = IONotificationPortGetRunLoopSource(port).takeUnretainedValue()
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)

        watch(kIOFirstMatchNotification, on: port) { context, iterator in
            TypingInterfaceWatcher.onMain(context) { $0.readAttached(iterator) }
        }.map(readAttached)
        watch(kIOTerminatedNotification, on: port) { context, iterator in
            TypingInterfaceWatcher.onMain(context) { $0.readDetached(iterator) }
        }.map(readDetached)
    }

    func stop() {
        iterators.forEach { IOObjectRelease($0) }
        iterators = []
        if let port { IONotificationPortDestroy(port) }
        port = nil
    }

    private func watch(
        _ notification: String,
        on port: IONotificationPortRef,
        _ callback: @escaping IOServiceMatchingCallback
    ) -> io_iterator_t? {
        let matching = IOServiceMatching(kIOHIDDeviceKey) as NSMutableDictionary
        matching[kIOHIDVendorIDKey] = vendorID
        matching[kIOHIDDeviceUsagePageKey] = kHIDPage_GenericDesktop
        matching[kIOHIDDeviceUsageKey] = kHIDUsage_GD_Keyboard

        var iterator: io_iterator_t = 0
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard IOServiceAddMatchingNotification(port, notification, matching, callback, context, &iterator)
            == KERN_SUCCESS else { return nil }
        iterators.append(iterator)
        return iterator
    }

    private func readAttached(_ iterator: io_iterator_t) {
        forEachService(in: iterator) { service, id in
            onAttach?(Keyboard(
                registryID: id,
                name: property(kIOHIDProductKey, of: service) as? String ?? "ZSA keyboard",
                productID: property(kIOHIDProductIDKey, of: service) as? Int ?? 0
            ))
        }
    }

    private func readDetached(_ iterator: io_iterator_t) {
        forEachService(in: iterator) { _, id in onDetach?(id) }
    }

    /// Reads the iterator to its end, which IOKit requires before it notifies again.
    private func forEachService(in iterator: io_iterator_t, _ body: (io_service_t, UInt64) -> Void) {
        while case let service = IOIteratorNext(iterator), service != 0 {
            var id: UInt64 = 0
            IORegistryEntryGetRegistryEntryID(service, &id)
            body(service, id)
            IOObjectRelease(service)
        }
    }

    private func property(_ key: String, of service: io_service_t) -> Any? {
        IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    /// IOKit calls back on the main run loop, where the port is scheduled.
    private nonisolated static func onMain(
        _ context: UnsafeMutableRawPointer?,
        _ body: @MainActor (TypingInterfaceWatcher) -> Void
    ) {
        guard let context else { return }
        nonisolated(unsafe) let pointer = context
        MainActor.assumeIsolated {
            body(Unmanaged<TypingInterfaceWatcher>.fromOpaque(pointer).takeUnretainedValue())
        }
    }
}
