/// What the app knows about the keyboard right now.
public struct KeyboardStatus: Equatable, Sendable {
    public enum Link: Equatable, Sendable {
        case stopped
        case searching
        case connected(name: String)
        /// A ZSA keyboard other than the Voyager.
        case unsupported(name: String)
        /// The Voyager is there but cannot be opened; it is tried again.
        case unavailable(name: String, reason: HIDTransportError)
    }

    public var link: Link
    public var protocolVersion: Int?
    /// Nil until the keyboard answers.
    public var firmware: KeyboardFirmware?
    /// Highest active layer.
    public var layer: Int

    public init(
        link: Link = .stopped,
        protocolVersion: Int? = nil,
        firmware: KeyboardFirmware? = nil,
        layer: Int = 0
    ) {
        self.link = link
        self.protocolVersion = protocolVersion
        self.firmware = firmware
        self.layer = layer
    }
}
