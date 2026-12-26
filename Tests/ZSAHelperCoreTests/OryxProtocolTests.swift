import Testing
@testable import ZSAHelperCore

/// Pads a packet to a full 32-byte report, as the keyboard sends it.
func report(_ bytes: UInt8...) -> [UInt8] {
    report(bytes)
}

func report(_ bytes: [UInt8]) -> [UInt8] {
    bytes + [UInt8](repeating: 0, count: OryxReport.size - bytes.count)
}

func firmwareReport(_ id: String) -> [UInt8] {
    report([0x00] + Array(id.utf8) + [0xfe])
}

@Suite("Oryx events")
struct OryxEventTests {
    @Test func parsesTheProtocolVersion() {
        #expect(OryxEvent(report: report(0xfe, 0x05, 0xfe)) == .protocolVersion(5))
    }

    @Test func parsesTheFirmwareAsLayoutAndRevision() {
        #expect(OryxEvent(report: firmwareReport("aOa9o/nlzDl9"))
            == .firmware(.oryx(layoutID: "aOa9o", revisionID: "nlzDl9")))
    }

    @Test(arguments: ["custom", "a/b/c", "/abc", "abc/", "a b/c", "ñ/c"])
    func keepsFirmwareIdsThatAreNotFromOryx(id: String) {
        #expect(OryxEvent(report: firmwareReport(id)) == .firmware(.other(id)))
    }

    @Test func parsesPairingAndLayers() {
        #expect(OryxEvent(report: report(0x04, 0xfe)) == .pairingSuccess)
        #expect(OryxEvent(report: report(0x05, 0x02, 0xfe)) == .layer(2))
    }

    @Test func readsKeyEventsAsColumnFirstThenRow() {
        #expect(OryxEvent(report: report(0x06, 0x04, 0x08, 0xfe)) == .keyDown(row: 8, column: 4))
        #expect(OryxEvent(report: report(0x07, 0x02, 0x00, 0xfe)) == .keyUp(row: 0, column: 2))
    }

    @Test func parsesErrorsAndUnknownEvents() {
        #expect(OryxEvent(report: report(0xff, 0x04)) == .error(4))
        #expect(OryxEvent(report: report(0x42)) == .unknown(0x42))
    }

    @Test func treatsTruncatedReportsAsUnknown() {
        #expect(OryxEvent(report: [0x06, 0x04]) == .unknown(0x06))
        #expect(OryxEvent(report: [0x05]) == .unknown(0x05))
        #expect(OryxEvent(report: []) == .unknown(nil))
    }
}

@Suite("Oryx commands")
struct OryxCommandTests {
    @Test func fillAWholeReport() {
        #expect(OryxCommand.pair.report == report(0x01))
        #expect(OryxCommand.firmwareVersion.report == report(0x00))
        #expect(OryxCommand.protocolVersion.report == report(0xfe))
        #expect(OryxCommand.moveToLayer(3).report == report(0x04, 0x01, 0x03))
    }

    /// The app must not change anything on the keyboard but the active layer. A new command breaks this
    /// `switch` on purpose: think twice before adding it.
    @Test func onlyMoveToALayerBesidesAsking() {
        func changesTheKeyboard(_ command: OryxCommand) -> Bool {
            switch command {
            case .firmwareVersion, .pair, .protocolVersion: false
            case .moveToLayer: true
            }
        }
        let commands = [OryxCommand.firmwareVersion, .pair, .protocolVersion, .moveToLayer(1)]
        #expect(commands.map(\.report[0]) == [0x00, 0x01, 0xfe, 0x04])
        #expect(commands.filter(changesTheKeyboard) == [.moveToLayer(1)])
    }

    @Test func supportTheProtocolsWithTheSameLayerAndKeyEvents() {
        #expect(OryxCommand.supportedProtocolVersions == [4, 5, 6])
    }
}
