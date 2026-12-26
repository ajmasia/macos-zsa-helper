import Testing
@testable import ZSAHelperCore

@MainActor
@Suite("Keyboard connection")
struct KeyboardConnectionTests {
    let transport = FakeTransport()
    let scheduler = ManualScheduler()
    let connection: KeyboardConnection

    private let handshake = [OryxCommand.protocolVersion, .firmwareVersion, .pair].map(\.report)

    init() {
        connection = KeyboardConnection(transport: transport, scheduler: scheduler)
    }

    @Test func searchesUntilAKeyboardAppears() {
        #expect(connection.status.link == .stopped)
        connection.start()
        #expect(transport.running)
        #expect(connection.status.link == .searching)
        transport.attach(.voyager)
        #expect(connection.status.link == .connected(name: "Voyager"))
    }

    @Test func asksForVersionsAndThenPairs() {
        connection.start()
        transport.attach(.voyager)
        #expect(transport.sent == handshake)
    }

    @Test func turnsReportsIntoStatus() {
        connection.start()
        transport.attach(.voyager)
        transport.receive(report(0xfe, 0x05, 0xfe), from: .voyager)
        transport.receive(firmwareReport("aOa9o/nlzDl9"), from: .voyager)
        transport.receive(report(0x05, 0x02, 0xfe), from: .voyager)
        #expect(connection.status.protocolVersion == 5)
        #expect(connection.status.firmware == .oryx(layoutID: "aOa9o", revisionID: "nlzDl9"))
        #expect(connection.status.layer == 2)
    }

    @Test func notifiesOnlyRealChanges() {
        var layers: [Int?] = []
        connection.onChange = { layers.append($0.layer) }
        connection.start()
        transport.attach(.voyager)
        layers = []
        transport.receive(report(0x05, 0x02, 0xfe), from: .voyager)
        transport.receive(report(0x05, 0x02, 0xfe), from: .voyager)
        transport.receive(report(0x06, 0x02, 0x01, 0xfe), from: .voyager)
        #expect(layers == [2])
    }

    @Test func passesKeyPressesOn() {
        var events: [KeyEvent] = []
        connection.onKey = { events.append($0) }
        connection.start()
        transport.attach(.voyager)
        transport.receive(report(0x06, 0x02, 0x01, 0xfe), from: .voyager)
        transport.receive(report(0x07, 0x02, 0x01, 0xfe), from: .voyager)
        let key = MatrixPosition(row: 1, column: 2)
        #expect(events == [KeyEvent(key: key, isDown: true), KeyEvent(key: key, isDown: false)])
    }

    /// Otherwise what was known about the first one, such as its pressed keys, would pass to the second.
    @Test func tellsThatOneKeyboardLeftWhenAnotherTakesOver() {
        var links: [KeyboardStatus.Link] = []
        connection.start()
        transport.attach(.voyager)
        transport.attach(.secondVoyager)
        connection.onChange = { links.append($0.link) }
        transport.detach(.voyager)
        #expect(links == [.searching, .connected(name: "Voyager")])
    }

    @Test func forgetsTheKeyboardWhenUnpluggedAndReconnects() {
        connection.start()
        transport.attach(.voyager)
        transport.receive(firmwareReport("aOa9o/nlzDl9"), from: .voyager)
        transport.receive(report(0x05, 0x02, 0xfe), from: .voyager)
        transport.detach(.voyager)
        #expect(connection.status == KeyboardStatus(link: .searching))
        #expect(transport.closed == [HIDDeviceInfo.voyager.id])

        transport.attach(.secondVoyager)
        #expect(connection.status.link == .connected(name: "Voyager"))
        #expect(transport.sent == handshake + handshake)
    }

    /// Unplugging may show up first as a failure to send, and its notice may come late or never.
    @Test func connectsToTheReturningKeyboardWithoutANoticeOfItsRemoval() {
        connection.start()
        transport.attach(.voyager)
        transport.sendError = .failed("gone")
        transport.openError = .failed("gone")
        scheduler.advance(by: .seconds(3))
        transport.sendError = nil
        transport.openError = nil
        transport.attach(.secondVoyager)
        #expect(transport.opened == [1, 2])
        #expect(connection.status.link == .connected(name: "Voyager"))
    }

    @Test func ignoresReportsFromOtherKeyboards() {
        connection.start()
        transport.attach(.voyager)
        transport.receive(report(0x05, 0x02, 0xfe), from: .secondVoyager)
        #expect(connection.status.layer == nil)
    }

    @Test func reportsUnsupportedKeyboardsWithoutTouchingThem() {
        connection.start()
        transport.attach(.moonlander)
        #expect(connection.status.link == .unsupported(name: "Moonlander"))
        #expect(transport.opened.isEmpty)
        #expect(transport.sent.isEmpty)
        transport.attach(.voyager)
        #expect(connection.status.link == .connected(name: "Voyager"))
        transport.detach(.voyager)
        #expect(connection.status.link == .unsupported(name: "Moonlander"))
    }

    @Test func fallsBackToAnotherVoyagerWhenTheActiveOneLeaves() {
        connection.start()
        transport.attach(.voyager)
        transport.attach(.secondVoyager)
        #expect(transport.opened == [1])
        transport.detach(.voyager)
        #expect(transport.opened == [1, 2])
    }

    @Test func reportsFirmwareThatIsNotFromOryx() {
        connection.start()
        transport.attach(.voyager)
        transport.receive(firmwareReport("custom"), from: .voyager)
        #expect(connection.status.firmware == .other("custom"))
    }

    @Test func reportsAVoyagerWhoseFirmwareHasNoOryxInterface() {
        connection.start()
        transport.attach(.voyagerTyping)
        #expect(connection.status.link == .searching)
        scheduler.advance(by: .seconds(1))
        #expect(connection.status == KeyboardStatus(link: .connected(name: "Voyager"), firmware: .silent))
        #expect(transport.opened.isEmpty)
        transport.detach(.voyagerTyping)
        #expect(connection.status == KeyboardStatus(link: .searching))
    }

    /// The interfaces of one keyboard come and go one by one.
    @Test func waitsForTheOryxInterfaceOfAKeyboardThatIsAppearingOrLeaving() {
        var links: [KeyboardStatus.Link] = []
        connection.start()
        connection.onChange = { if links.last != $0.link { links.append($0.link) } }
        transport.attach(.voyagerTyping)
        transport.attach(.voyager)
        transport.detach(.voyager)
        transport.detach(.voyagerTyping)
        scheduler.advance(by: .seconds(1))
        #expect(links == [.connected(name: "Voyager"), .searching])
    }

    @Test func treatsSilentFirmwareAsNotFromOryxUntilItAnswers() {
        connection.start()
        transport.attach(.voyager)
        #expect(connection.status.firmware == nil)
        scheduler.advance(by: .seconds(3))
        #expect(connection.status.firmware == .silent)
        transport.receive(firmwareReport("aOa9o/nlzDl9"), from: .voyager)
        #expect(connection.status.firmware == .oryx(layoutID: "aOa9o", revisionID: "nlzDl9"))
    }

    @Test func asksForTheFirmwareAgainWhenTheAnswerIsLost() {
        connection.start()
        transport.attach(.voyager)
        scheduler.advance(by: .seconds(6))
        #expect(transport.sent.filter { $0 == OryxCommand.firmwareVersion.report }.count == 3)
        transport.receive(firmwareReport("aOa9o/nlzDl9"), from: .voyager)
        scheduler.advance(by: .seconds(6))
        #expect(transport.sent.filter { $0 == OryxCommand.firmwareVersion.report }.count == 3)
    }

    @Test func retriesWithGrowingDelaysWhenItCannotOpenTheKeyboard() {
        transport.openError = .failed("busy")
        connection.start()
        transport.attach(.voyager)
        #expect(connection.status.link == .unavailable(name: "Voyager", reason: .failed("busy")))
        #expect(scheduler.pendingCount == 1)
        transport.openError = nil
        scheduler.advance(by: .milliseconds(999))
        #expect(transport.opened.isEmpty)
        scheduler.advance(by: .milliseconds(1))
        #expect(connection.status.link == .connected(name: "Voyager"))
    }

    @Test func reportsMissingPermission() {
        transport.openError = .notPermitted
        connection.start()
        transport.attach(.voyager)
        #expect(connection.status.link == .unavailable(name: "Voyager", reason: .notPermitted))
    }

    @Test func waitsForAnotherAppToReleaseTheKeyboard() {
        transport.openError = .inUse
        connection.start()
        transport.attach(.voyager)
        #expect(connection.status.link == .unavailable(name: "Voyager", reason: .inUse))
        // However long it takes, it connects within two seconds of the release.
        scheduler.advance(by: .seconds(60))
        transport.openError = nil
        scheduler.advance(by: .seconds(2))
        #expect(connection.status.link == .connected(name: "Voyager"))
    }

    @Test func noticesWhenAnotherAppTakesTheKeyboard() {
        connection.start()
        transport.attach(.voyager)
        transport.receive(firmwareReport("aOa9o/nlzDl9"), from: .voyager)
        transport.receive(report(0x05, 0x02, 0xfe), from: .voyager)
        scheduler.advance(by: .seconds(30))
        #expect(connection.status.layer == 2)

        transport.sendError = .inUse
        transport.openError = .inUse
        scheduler.advance(by: .seconds(3))
        #expect(connection.status == KeyboardStatus(link: .unavailable(name: "Voyager", reason: .inUse)))
    }

    /// The firmware silently drops the pairing when one of its reports cannot be sent.
    @Test func keepsPairingWhileConnected() {
        connection.start()
        transport.attach(.voyager)
        transport.receive(firmwareReport("aOa9o/nlzDl9"), from: .voyager)
        scheduler.advance(by: .seconds(6))
        #expect(transport.sent == handshake + [OryxCommand.pair.report, OryxCommand.pair.report])
    }

    @Test func closesAndRetriesWhenSendingFails() {
        transport.sendError = .failed("gone")
        connection.start()
        transport.attach(.voyager)
        #expect(transport.closed == [1])
        transport.sendError = nil
        scheduler.advance(by: .seconds(1))
        #expect(connection.status.link == .connected(name: "Voyager"))
    }

    @Test func pairsAgainAfterWakingUp() {
        connection.start()
        transport.attach(.voyager)
        transport.wake()
        #expect(transport.sent == handshake)
        scheduler.advance(by: .milliseconds(1500))
        #expect(transport.sent == handshake + handshake)
        #expect(transport.opened == [1])
    }

    /// Layer keys may be released while the Mac sleeps, and older firmware does not report the layer
    /// when pairing.
    @Test func forgetsTheLayerAfterWakingUp() {
        connection.start()
        transport.attach(.voyager)
        transport.receive(report(0x05, 0x02, 0xfe), from: .voyager)
        transport.wake()
        scheduler.advance(by: .milliseconds(1500))
        #expect(connection.status.layer == nil)
    }

    @Test func stopReleasesEverything() {
        connection.start()
        transport.attach(.voyager)
        transport.wake()
        connection.stop()
        #expect(transport.closed == [1])
        #expect(!transport.running)
        #expect(scheduler.pendingCount == 0)
        #expect(connection.status == KeyboardStatus())
    }
}

// MARK: - Moving to a layer

extension KeyboardConnectionTests {
    @Test func movesToALayer() {
        connection.moveToLayer(1)
        #expect(transport.sent.isEmpty)
        connection.start()
        transport.attach(.voyager)
        connection.moveToLayer(1)
        connection.moveToLayer(300)
        #expect(transport.sent == handshake + [OryxCommand.moveToLayer(1).report])
    }

    /// The layer is asked for while the status is changing.
    @Test func recoversWhenMovingToALayerFails() {
        connection.onChange = { [connection] in
            if $0.layer == 0 { connection.moveToLayer(1) }
        }
        connection.start()
        transport.attach(.voyager)
        transport.sendError = .failed("no")
        transport.receive(report(0x05, 0x00, 0xfe), from: .voyager)
        #expect(connection.status == KeyboardStatus(link: .unavailable(name: "Voyager", reason: .failed("no"))))
        transport.sendError = nil
        scheduler.advance(by: .seconds(1))
        #expect(connection.status.link == .connected(name: "Voyager"))
    }
}
