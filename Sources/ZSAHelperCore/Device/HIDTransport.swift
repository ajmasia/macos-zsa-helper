/// An interface of a connected ZSA keyboard.
public struct HIDDeviceInfo: Equatable, Identifiable, Sendable {
    /// Unique while the keyboard stays connected.
    public let id: UInt64
    public let name: String
    public let productID: Int
    /// Whether this is the raw HID interface, and not the one that types.
    public let speaksOryx: Bool

    public init(id: UInt64, name: String, productID: Int, speaksOryx: Bool = true) {
        self.id = id
        self.name = name
        self.productID = productID
        self.speaksOryx = speaksOryx
    }

    /// Other ZSA keyboards share the vendor id, so the product id tells the Voyager apart.
    public var isVoyager: Bool { productID == 0x1977 }
}

public enum HIDTransportError: Error, Equatable, Sendable {
    /// macOS refused access to the keyboard.
    case notPermitted
    /// Another app holds the keyboard for itself. Keymapp does while it is open.
    case inUse
    case failed(String)
}

public enum HIDTransportEvent: Sendable {
    case attached(HIDDeviceInfo)
    case detached(HIDDeviceInfo.ID)
    case report([UInt8], from: HIDDeviceInfo.ID)
    case systemDidWake
}

/// Everything the connection needs from the system, so it can be tested without a keyboard.
@MainActor
public protocol HIDTransport: AnyObject {
    var onEvent: (@MainActor (HIDTransportEvent) -> Void)? { get set }
    /// Starts watching for the raw HID and the typing interfaces of ZSA keyboards. Those already
    /// connected are reported as attached.
    func start()
    func stop()
    func open(_ id: HIDDeviceInfo.ID) throws(HIDTransportError)
    func send(_ report: [UInt8], to id: HIDDeviceInfo.ID) throws(HIDTransportError)
    func close(_ id: HIDDeviceInfo.ID)
}
