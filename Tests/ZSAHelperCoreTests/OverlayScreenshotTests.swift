import Testing
@testable import ZSAHelperCore

/// The overlay gets out of the way of a screenshot taken with a key of the keyboard.
@MainActor
@Suite("Overlay and screenshots")
struct OverlayScreenshotTests {
    private final class Screen {
        var isTakingScreenshot = false
    }

    private let scheduler = ManualScheduler()
    private let model: OverlayModel
    private let layout: Layout
    private let screen = Screen()
    /// Holds layer 1, where the capture key takes a screenshot. On layer 0 that key is Enter.
    private let layerKey = VoyagerGeometry.keys[24].matrix
    private let captureKey = VoyagerGeometry.keys[51].matrix

    init() throws {
        layout = try .withScreenshot("KC_4", [.command, .shift])
        model = OverlayModel(scheduler: scheduler)
        model.isTakingScreenshot = { [screen] in screen.isTakingScreenshot }
    }

    private func report(_ layer: Int?, link: KeyboardStatus.Link = .connected(name: "Voyager")) {
        model.update(
            status: KeyboardStatus(
                link: link, firmware: .oryx(layoutID: "aOa9o", revisionID: "m57ozV"), layer: layer
            ),
            layout: .loaded(LoadedLayout(layout: layout, source: .cache, requested: layout.id, refreshProblem: nil))
        )
    }

    private func press(_ key: MatrixPosition) { model.handle(KeyEvent(key: key, isDown: true)) }
    private func release(_ key: MatrixPosition) { model.handle(KeyEvent(key: key, isDown: false)) }

    private func rest() {
        report(0)
        scheduler.advance(by: .seconds(1))
    }

    private func holdLayer() {
        press(layerKey)
        report(1)
        scheduler.advance(by: .milliseconds(200))
    }

    private func letGo() {
        release(layerKey)
        scheduler.advance(by: .milliseconds(5))
        report(0)
    }

    private func capture() {
        press(captureKey)
        release(captureKey)
    }

    @Test func hidesAtOnce() {
        rest()
        holdLayer()
        #expect(model.isVisible)
        press(captureKey)
        #expect(!model.isVisible)
        #expect(model.hidesAtOnce)
    }

    @Test func staysHiddenUntilTheLayerChanges() {
        rest()
        holdLayer()
        capture()
        // The layout may be refreshed meanwhile, for example.
        report(1)
        scheduler.advance(by: .seconds(30))
        #expect(!model.isVisible)
        letGo()
        scheduler.advance(by: .seconds(1))
        #expect(!model.isVisible)
        holdLayer()
        #expect(model.isVisible)
        #expect(!model.hidesAtOnce)
    }

    @Test func doesNotFlashWhenLettingGoOfTheLayer() {
        rest()
        holdLayer()
        capture()
        scheduler.advance(by: .seconds(5))
        var changes = 0
        model.onChange = { [model] in if model.isVisible { changes += 1 } }
        letGo()
        scheduler.advance(by: .seconds(5))
        #expect(changes == 0)
    }

    @Test func aCaptureBeforeTheOverlayShowsKeepsItHidden() {
        rest()
        press(layerKey)
        report(1)
        capture()
        scheduler.advance(by: .seconds(5))
        #expect(!model.isVisible)
    }

    @Test func anotherLayerDoesNotShowDuringTheScreenshot() {
        rest()
        holdLayer()
        capture()
        screen.isTakingScreenshot = true
        letGo()
        scheduler.advance(by: .seconds(1))
        holdLayer()
        scheduler.advance(by: .seconds(5))
        #expect(!model.isVisible)
        screen.isTakingScreenshot = false
        scheduler.advance(by: .seconds(1))
        #expect(model.isVisible)
    }

    @Test func aPinnedOverlayComesBackAfterTheScreenshot() {
        rest()
        model.togglePin()
        holdLayer()
        capture()
        #expect(!model.isVisible)
        #expect(model.isPinned)
        letGo()
        // macOS takes a moment to start.
        scheduler.advance(by: .milliseconds(500))
        screen.isTakingScreenshot = true
        scheduler.advance(by: .seconds(50))
        #expect(!model.isVisible)
        screen.isTakingScreenshot = false
        scheduler.advance(by: .milliseconds(200))
        #expect(model.isVisible)
        #expect(scheduler.pendingCount == 0)
    }

    /// Command + Shift + 3 asks for nothing, so there may be nothing to see.
    @Test func aPinnedOverlayComesBackAfterAScreenshotThatIsNotSeen() {
        rest()
        model.togglePin()
        holdLayer()
        capture()
        scheduler.advance(by: .milliseconds(900))
        #expect(!model.isVisible)
        scheduler.advance(by: .milliseconds(700))
        #expect(model.isVisible)
    }

    /// macOS may leave windows behind.
    @Test func comesBackEvenIfTheScreenshotNeverSeemsToEnd() {
        rest()
        model.togglePin()
        holdLayer()
        capture()
        screen.isTakingScreenshot = true
        scheduler.advance(by: .seconds(59))
        #expect(!model.isVisible)
        scheduler.advance(by: .seconds(1))
        #expect(model.isVisible)
    }

    @Test func pressingItAgainWaitsAgain() {
        rest()
        model.togglePin()
        holdLayer()
        capture()
        scheduler.advance(by: .milliseconds(900))
        capture()
        scheduler.advance(by: .milliseconds(900))
        #expect(!model.isVisible)
    }

    @Test func pinningDuringTheScreenshotWaitsForIt() {
        rest()
        holdLayer()
        capture()
        screen.isTakingScreenshot = true
        model.togglePin()
        scheduler.advance(by: .seconds(5))
        #expect(!model.isVisible)
        screen.isTakingScreenshot = false
        scheduler.advance(by: .seconds(1))
        #expect(model.isVisible)
    }

    /// The same key does something else on the base layer, as in a combo with the key of the layer.
    @Test func theSameKeyOnTheBaseLayerDoesNotHideIt() {
        rest()
        model.togglePin()
        press(layerKey)
        capture()
        #expect(model.isVisible)
    }

    @Test func losingTheKeyboardDoesNotKeepItHidden() {
        rest()
        holdLayer()
        capture()
        report(nil, link: .searching)
        rest()
        holdLayer()
        scheduler.advance(by: .seconds(2))
        #expect(model.isVisible)
    }

    @Test func canBeSwitchedOff() {
        model.settings.hidesForScreenshots = false
        rest()
        holdLayer()
        capture()
        #expect(model.isVisible)
    }

    @Test(arguments: [
        ("KC_3", [.command, .shift]), ("KC_4", [.command, .shift, .control]), ("KC_5", [.shift, .command]),
    ] as [(String, Layout.Modifiers)])
    func knowsTheKeysThatTakeAScreenshot(code: String, modifiers: Layout.Modifiers) throws {
        let layout = try Layout.withScreenshot(code, modifiers)
        #expect(layout.takesScreenshot(51, onLayer: 1, base: 0))
        #expect(!layout.takesScreenshot(51, onLayer: 0, base: 0))
    }

    @Test(arguments: [
        ("KC_6", [.command, .shift]), ("KC_4", [.command]), ("KC_4", []), ("KC_4", [.command, .shift, .option]),
        ("KC_PSCR", []),
    ] as [(String, Layout.Modifiers)])
    func otherKeysDoNotTakeAScreenshot(code: String, modifiers: Layout.Modifiers) throws {
        #expect(try !Layout.withScreenshot(code, modifiers).takesScreenshot(51, onLayer: 1, base: 0))
    }
}

extension Layout {
    fileprivate static func withScreenshot(_ code: String, _ modifiers: Modifiers) throws -> Layout {
        let id = try #require(RevisionID(layout: "aOa9o", revision: "m57ozV"))
        var base = [Key](repeating: Key(tap: Action(code: "KC_A")), count: keyCount)
        base[51] = Key(tap: Action(code: "KC_ENTER"))
        var nav = [Key](repeating: Key(), count: keyCount)
        nav[51] = Key(tap: Action(code: code, modifiers: modifiers))
        return Layout(
            id: id, title: "Test",
            layers: [
                Layer(index: 0, title: "Base", color: nil, keys: base),
                Layer(index: 1, title: "Nav", color: nil, keys: nav),
            ],
            navigators: []
        )
    }
}
