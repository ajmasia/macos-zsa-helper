import Testing
@testable import ZSAHelperCore

@MainActor
@Suite("Active layer name")
struct ActiveLayerNameTests {
    private let scheduler = ManualScheduler()
    private let active: ActiveLayerName

    init() {
        active = ActiveLayerName(scheduler: scheduler)
    }

    private func report(
        _ layer: Int?, link: KeyboardStatus.Link = .connected(name: "Voyager"), base: Int? = 0, quiet: Int? = nil
    ) throws {
        let layout = try Layout(json: Fixture.trackpad.data)
        var settings = Settings()
        if let quiet { settings.setQuiet(true, layer: quiet, in: layout.id) }
        active.update(
            status: KeyboardStatus(
                link: link, firmware: .oryx(layoutID: "aOa9o", revisionID: "m57ozV"), layer: layer
            ),
            layout: .loaded(LoadedLayout(layout: layout, source: .cache, requested: layout.id, refreshProblem: nil)),
            base: base, settings: settings
        )
    }

    @Test func namesTheBaseLayerOnAQuietOne() throws {
        var changes = 0
        try report(0, quiet: 1)
        active.onChange = { changes += 1 }
        try report(1, quiet: 1)
        scheduler.advance(by: .seconds(1))
        #expect(active.name == "Base")
        #expect(changes == 0)
        // Once the keyboard rests on it there is nothing else to name.
        try report(1, base: 1, quiet: 1)
        scheduler.advance(by: .seconds(1))
        #expect(active.name == "Nav")
    }

    @Test func followsTheLayer() throws {
        try report(0)
        #expect(active.name == "Base")
        try report(1)
        #expect(active.name == "Base")
        scheduler.advance(by: .milliseconds(150))
        #expect(active.name == "Nav")
    }

    @Test func ignoresQuickTaps() throws {
        var changes = 0
        try report(0)
        active.onChange = { changes += 1 }
        try report(1)
        scheduler.advance(by: .milliseconds(100))
        try report(0)
        scheduler.advance(by: .seconds(1))
        #expect(changes == 0)
        #expect(active.name == "Base")
    }

    @Test func disappearsAtOnceWithoutAKeyboard() throws {
        try report(0)
        try report(1)
        try report(1, link: .searching)
        #expect(active.name == nil)
        scheduler.advance(by: .seconds(1))
        #expect(active.name == nil)
        try report(nil)
        #expect(active.name == nil)
    }

    @Test func shortensLongNames() throws {
        let keys = [Any](repeating: [String: Any](), count: 52)
        let data = try Fixture.revision(["layers": [["title": "Navigation keys", "keys": keys]]])
        let layout = try Layout(json: data)
        active.update(
            status: KeyboardStatus(
                link: .connected(name: "Voyager"), firmware: .oryx(layoutID: "a", revisionID: "b"), layer: 0
            ),
            layout: .loaded(LoadedLayout(layout: layout, source: .cache, requested: layout.id, refreshProblem: nil)),
            base: 0, settings: Settings()
        )
        #expect(active.name == "Navigation…")
    }
}
