/// Raw HID reports of the Oryx protocol, without a report id.
public enum OryxReport {
    public static let size = 32

    /// Ends the parameters of a packet (`ORYX_STOP_BIT` in the firmware, -2 as an unsigned byte).
    static let stopByte: UInt8 = 0xfe
}

/// What the keyboard says about the firmware it runs.
public enum KeyboardFirmware: Equatable, Sendable {
    /// Built by Oryx, which identifies it as `layoutID/revisionID`.
    case oryx(layoutID: String, revisionID: String)
    /// It answers, but its id is not an Oryx one.
    case other(String)
    /// It never answered the Oryx protocol.
    case silent

    init(id: String) {
        let parts = id.split(separator: "/", omittingEmptySubsequences: false)
        let isOryx = parts.count == 2 && parts.allSatisfy { part in
            !part.isEmpty && part.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
        }
        self = isOryx ? .oryx(layoutID: String(parts[0]), revisionID: String(parts[1])) : .other(id)
    }
}

/// Events the keyboard sends over the Oryx raw HID protocol.
public enum OryxEvent: Equatable, Sendable {
    case firmware(KeyboardFirmware)
    case pairingSuccess
    case layer(Int)
    case keyDown(row: Int, column: Int)
    case keyUp(row: Int, column: Int)
    case protocolVersion(Int)
    case error(Int?)
    /// An event this app does not know, or a report too short for its type.
    case unknown(UInt8?)

    /// The first byte is the event code (`Oryx_Event_Code` in the firmware), then its parameters.
    public init(report: [UInt8]) {
        guard let code = report.first else {
            self = .unknown(nil)
            return
        }
        let parameters = report.dropFirst().map(Int.init)

        switch code {
        case 0x00:
            let id = report.dropFirst().prefix { $0 != OryxReport.stopByte && $0 != 0 }
            // Lossy on purpose: a garbled id is shown as firmware that is not from Oryx.
            // swiftlint:disable:next optional_data_string_conversion
            self = .firmware(KeyboardFirmware(id: String(decoding: id, as: UTF8.self)))
        case 0x04:
            self = .pairingSuccess
        case 0x05 where parameters.count >= 1:
            self = .layer(parameters[0])
        // The firmware sends the column first, then the row.
        case 0x06 where parameters.count >= 2:
            self = .keyDown(row: parameters[1], column: parameters[0])
        case 0x07 where parameters.count >= 2:
            self = .keyUp(row: parameters[1], column: parameters[0])
        case 0xfe where parameters.count >= 1:
            self = .protocolVersion(parameters[0])
        case 0xff:
            self = .error(parameters.first)
        default:
            self = .unknown(code)
        }
    }
}
