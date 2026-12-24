import Testing
@testable import ZSAHelperCore

@Suite("Status text")
struct StatusTextTests {
    private func lines(_ status: KeyboardStatus) -> [String] {
        StatusText.lines(for: status)
    }

    @Test func describesTheConnection() {
        #expect(lines(KeyboardStatus()) == ["Not running"])
        #expect(lines(KeyboardStatus(link: .searching)) == ["Looking for your ZSA keyboard…"])
        #expect(lines(KeyboardStatus(link: .unsupported(name: "Moonlander")))
            == ["Moonlander is not supported, only the Voyager is"])
        #expect(lines(KeyboardStatus(link: .unavailable(name: "Voyager", reason: .notPermitted)))
            == ["macOS does not allow reading the Voyager"])
        #expect(lines(KeyboardStatus(link: .unavailable(name: "Voyager", reason: .inUse)))
            == ["Keymapp is using the keyboard. Close it to continue"])
        #expect(lines(KeyboardStatus(link: .unavailable(name: "Voyager", reason: .failed("busy"))))
            == ["Cannot connect to the Voyager, trying again…"])
    }

    @Test func showsLayoutRevisionAndLayer() {
        let status = KeyboardStatus(
            link: .connected(name: "Voyager"),
            protocolVersion: 5,
            firmware: .oryx(layoutID: "aOa9o", revisionID: "nlzDl9"),
            layer: 2
        )
        #expect(lines(status) == ["Voyager connected", "Layout aOa9o, revision nlzDl9", "Active layer: 2"])
    }

    @Test func doesNotGuessTheLayer() {
        let status = KeyboardStatus(
            link: .connected(name: "Voyager"),
            firmware: .oryx(layoutID: "aOa9o", revisionID: "nlzDl9")
        )
        #expect(lines(status).last == "Active layer: unknown until it changes")
    }

    @Test func waitsForTheFirmware() {
        #expect(lines(KeyboardStatus(link: .connected(name: "Voyager")))
            == ["Voyager connected", "Reading the firmware…"])
    }

    @Test(arguments: [KeyboardFirmware.other("custom"), .silent])
    func reportsFirmwareThatIsNotFromOryx(firmware: KeyboardFirmware) {
        #expect(lines(KeyboardStatus(link: .connected(name: "Voyager"), firmware: firmware))
            == ["Voyager connected", "This firmware is not an Oryx layout"])
    }

    @Test func warnsAboutUntestedProtocols() {
        let status = KeyboardStatus(
            link: .connected(name: "Voyager"),
            protocolVersion: 9,
            firmware: .oryx(layoutID: "a", revisionID: "b")
        )
        #expect(lines(status).last == "Protocol version 9 has not been tested")
    }
}
