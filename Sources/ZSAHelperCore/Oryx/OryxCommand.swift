/// Commands sent to the keyboard (`Oryx_Command_Code` in the firmware). There are no others on purpose:
/// the only thing this app changes is the active layer, which the keyboard does not save.
public enum OryxCommand: Equatable, Sendable {
    case firmwareVersion
    case pair
    case protocolVersion
    /// Turns a layer on to stay, and the others off. It needs pairing.
    case moveToLayer(UInt8)

    /// Protocol versions this app has been tested against.
    public static let supportedProtocolVersions: Set<Int> = [4, 5, 6]

    public var report: [UInt8] {
        let bytes: [UInt8] = switch self {
        case .firmwareVersion: [0x00]
        case .pair: [0x01]
        case .moveToLayer(let layer): [0x04, 1, layer]
        case .protocolVersion: [0xfe]
        }
        return bytes + [UInt8](repeating: 0, count: OryxReport.size - bytes.count)
    }
}
