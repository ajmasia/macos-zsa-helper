import Testing
@testable import ZSAHelperCore

@Suite("Status text")
struct StatusTextTests {
    private let connected = KeyboardStatus(
        link: .connected(name: "Voyager"),
        protocolVersion: 5,
        firmware: .oryx(layoutID: "aOa9o", revisionID: "nlzDl9"),
        layer: 1
    )

    private func lines(_ status: KeyboardStatus, layout: CurrentLayout.State = .none) -> [String] {
        StatusText.lines(for: status, layout: layout)
    }

    private func loaded(
        _ fixture: Fixture, from source: LoadedLayout.Source, problem: OryxProblem? = nil
    ) throws -> CurrentLayout.State {
        .loaded(LoadedLayout(
            layout: try Layout(json: fixture.data), source: source,
            requested: try revision("nlzDl9"), refreshProblem: problem
        ))
    }

    @Test func namesTheLayoutAndTheLayer() throws {
        let state = try loaded(.oryx, from: .oryx)
        #expect(lines(connected, layout: state)
            == ["Voyager connected", "Personal Settings, revision nlzDl9", "Active layer: Nav"])
        var unknown = connected
        unknown.layer = 30
        #expect(lines(unknown, layout: state).last == "Active layer: 30")
    }

    @Test func saysWhenTheLayoutIsNotTheFlashedOne() throws {
        #expect(try lines(connected, layout: loaded(.trackpad, from: .olderRevision))[1...2]
            == ["Personal Settings, revision m57ozV", "Out of date: revision nlzDl9 could not be loaded"])
        #expect(try lines(connected, layout: loaded(.oryx, from: .cache, problem: .unreachable))[2]
            == "Could not reach Oryx, showing the saved layout")
        #expect(try lines(connected, layout: loaded(.oryx, from: .cache, problem: .noLayout))[2]
            == "Oryx did not return the layout, showing the saved one")
    }

    @Test func saysWhenThereIsNoLayout() throws {
        #expect(try lines(connected, layout: .loading(revision("nlzDl9")))
            == ["Voyager connected", "Loading layout aOa9o…", "Active layer: 1"])
        #expect(try lines(connected, layout: .unavailable(revision("nlzDl9"), .unreachable))
            == ["Voyager connected", "Layout aOa9o is not available, check the network", "Active layer: 1"])
        #expect(try lines(connected, layout: .unavailable(revision("nlzDl9"), .noLayout))[1]
            == "Oryx did not return layout aOa9o")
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
