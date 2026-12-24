/// Commands sent to the keyboard (`Oryx_Command_Code` in the firmware). Only version queries and
/// pairing exist on purpose: this app never changes layers, lights or anything else.
public enum OryxCommand: UInt8, CaseIterable, Sendable {
    case firmwareVersion = 0x00
    case pair = 0x01
    case protocolVersion = 0xfe

    /// Protocol versions this app has been tested against.
    public static let supportedProtocolVersions: Set<Int> = [4, 5, 6]

    public var report: [UInt8] {
        [rawValue] + [UInt8](repeating: 0, count: OryxReport.size - 1)
    }
}
