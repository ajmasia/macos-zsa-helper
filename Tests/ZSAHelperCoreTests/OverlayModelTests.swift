import Testing
@testable import ZSAHelperCore

@MainActor
@Suite("Overlay")
struct OverlayModelTests {
    private let scheduler = ManualScheduler()
    private let model: OverlayModel
    private var layout: Layout
    private let layerKey = MatrixPosition(row: 5, column: 0)
    private let comboKeys = [MatrixPosition(row: 3, column: 1), MatrixPosition(row: 9, column: 5)]

    /// The fixture has layers 0 to 6 and the last one is the auto-mouse layer.
    init() throws {
        layout = try Layout(json: Fixture.trackpad.data)
        model = OverlayModel(scheduler: scheduler)
    }

    private var shownLayer: OverlayLayer? {
        if case .layer(let layer) = model.content, model.isVisible { layer } else { nil }
    }

    private func report(_ layer: Int?, link: KeyboardStatus.Link = .connected(name: "Voyager")) {
        model.update(
            status: KeyboardStatus(
                link: link, firmware: .oryx(layoutID: "aOa9o", revisionID: "m57ozV"), layer: layer
            ),
            layout: .loaded(LoadedLayout(
                layout: layout, source: .cache, requested: layout.id, refreshProblem: nil
            ))
        )
    }

    private func press(_ keys: MatrixPosition...) { keys.forEach { model.handle(KeyEvent(key: $0, isDown: true)) } }
    private func release(_ keys: MatrixPosition...) { keys.forEach { model.handle(KeyEvent(key: $0, isDown: false)) } }

    /// In the order of the firmware: the key first, then the layer.
    private func hold(_ layer: Int) {
        press(layerKey)
        report(layer)
    }

    private func letGo(to layer: Int) {
        release(layerKey)
        scheduler.advance(by: .milliseconds(5))
        report(layer)
    }

    private func rest(on layer: Int) {
        report(layer)
        scheduler.advance(by: .seconds(1))
    }

    private func toggle(to layer: Int, holding time: Duration = .milliseconds(80)) {
        press(comboKeys[0], comboKeys[1])
        report(layer)
        scheduler.advance(by: time)
        release(comboKeys[0], comboKeys[1])
        scheduler.advance(by: .seconds(1))
    }

    @Test func showsAHeldLayerAfterADelay() {
        rest(on: 0)
        hold(1)
        scheduler.advance(by: .milliseconds(149))
        #expect(!model.isVisible)
        scheduler.advance(by: .milliseconds(1))
        #expect(shownLayer?.index == 1)
    }

    @Test func ignoresQuickLayerTaps() {
        rest(on: 0)
        hold(1)
        scheduler.advance(by: .milliseconds(100))
        letGo(to: 0)
        scheduler.advance(by: .seconds(5))
        #expect(!model.isVisible)
    }

    @Test func hidesAfterADelayStillShowingTheLayer() {
        rest(on: 0)
        hold(1)
        scheduler.advance(by: .seconds(5))
        letGo(to: 0)
        scheduler.advance(by: .milliseconds(299))
        #expect(shownLayer?.index == 1)
        scheduler.advance(by: .milliseconds(1))
        #expect(!model.isVisible)
        #expect(model.content == .layer(OverlayLayer(layout: layout, index: 1, base: 0)))
    }

    @Test func followsFromOneLayerToAnother() {
        rest(on: 0)
        hold(1)
        scheduler.advance(by: .seconds(1))
        report(2)
        #expect(shownLayer?.index == 2)
        letGo(to: 0)
        scheduler.advance(by: .milliseconds(200))
        hold(3)
        #expect(shownLayer?.index == 3)
        scheduler.advance(by: .seconds(1))
        #expect(shownLayer?.index == 3)
    }

    @Test func aLayerTurnedOnToStayBecomesTheBase() {
        rest(on: 0)
        toggle(to: 4)
        #expect(!model.isVisible)
        hold(1)
        scheduler.advance(by: .seconds(1))
        #expect(shownLayer == OverlayLayer(layout: layout, index: 1, base: 4))
        letGo(to: 4)
        scheduler.advance(by: .seconds(1))
        #expect(!model.isVisible)
        toggle(to: 0)
        #expect(!model.isVisible)
        model.togglePin()
        #expect(shownLayer == OverlayLayer(layout: layout, index: 0, base: 0))
    }

    @Test(arguments: [80, 115, 145])
    func aQuickToggleDoesNotFlash(milliseconds: Int) {
        var flashed = false
        rest(on: 0)
        model.onChange = { [model] in flashed = flashed || model.isVisible }
        toggle(to: 4, holding: .milliseconds(milliseconds))
        #expect(!flashed)
    }

    @Test func startsOnTheLayerTheKeyboardRestsOn() {
        rest(on: 4)
        #expect(!model.isVisible)
        model.togglePin()
        #expect(shownLayer == OverlayLayer(layout: layout, index: 4, base: 4))
    }

    @Test func aHeldLayerIsNeverTheBase() {
        rest(on: 0)
        hold(1)
        scheduler.advance(by: .seconds(60))
        #expect(shownLayer?.base == 0)
        // Typing on the layer while its key is held.
        press(comboKeys[0])
        release(comboKeys[0])
        scheduler.advance(by: .seconds(60))
        #expect(shownLayer?.base == 0)
    }

    @Test func theAutoMouseLayerIsNeverTheBase() {
        rest(on: 4)
        rest(on: 6)
        #expect(shownLayer == OverlayLayer(layout: layout, index: 6, base: 4))
        rest(on: 4)
        #expect(!model.isVisible)
    }

    @Test func forgetsTheBaseWhenTheKeyboardLeaves() {
        rest(on: 4)
        report(nil, link: .searching)
        report(nil)
        model.togglePin()
        #expect(shownLayer?.base == 0)
        rest(on: 0)
        #expect(shownLayer == OverlayLayer(layout: layout, index: 0, base: 0))
    }

    /// The release of a key can be lost while the Mac sleeps.
    @Test func forgetsHeldKeysWhenTheKeyboardStartsAgain() {
        rest(on: 0)
        press(comboKeys[0])
        report(nil)
        rest(on: 4)
        #expect(!model.isVisible)
    }

    @Test func pinsAndUnpins() {
        rest(on: 0)
        model.togglePin()
        #expect(model.isPinned)
        #expect(shownLayer?.index == 0)
        hold(1)
        #expect(shownLayer?.index == 1)
        letGo(to: 0)
        #expect(shownLayer?.index == 0)
        scheduler.advance(by: .seconds(60))
        #expect(model.isVisible)
        model.togglePin()
        #expect(!model.isVisible)
    }

    /// The menu shows it with a check mark.
    @Test func tellsWhenItIsPinnedWhileALayerIsShown() {
        rest(on: 0)
        hold(1)
        scheduler.advance(by: .seconds(1))
        var pins: [Bool] = []
        model.onChange = { [model] in pins.append(model.isPinned) }
        model.togglePin()
        model.togglePin()
        #expect(pins == [true, false])
    }

    @Test func pinningWhileALayerIsShownKeepsItOpen() {
        rest(on: 0)
        hold(1)
        scheduler.advance(by: .seconds(1))
        model.togglePin()
        letGo(to: 0)
        scheduler.advance(by: .seconds(1))
        #expect(shownLayer?.index == 0)
    }

    @Test func saysWhatIsWrongOnlyWhenPinned() throws {
        model.update(status: KeyboardStatus(link: .searching), layout: .none)
        scheduler.advance(by: .seconds(60))
        #expect(!model.isVisible)
        model.togglePin()
        #expect(model.content == .message("Looking for your ZSA keyboard…"))

        let noLayout = KeyboardStatus(
            link: .connected(name: "Voyager"), firmware: .oryx(layoutID: "aOa9o", revisionID: "nlzDl9"), layer: 1
        )
        model.update(status: noLayout, layout: .unavailable(try revision("nlzDl9"), .unreachable))
        #expect(model.content == .message("Layout aOa9o is not available, check the network"))
        model.update(status: KeyboardStatus(link: .connected(name: "Voyager"), firmware: .silent), layout: .none)
        #expect(model.content == .message("This firmware is not an Oryx layout"))
        model.togglePin()
        #expect(!model.isVisible)
    }

    @Test func aLayerWithoutALayoutShowsNothing() {
        model.update(status: KeyboardStatus(
            link: .connected(name: "Voyager"), firmware: .oryx(layoutID: "aOa9o", revisionID: "m57ozV"), layer: 2
        ), layout: .loading(layout.id))
        press(layerKey)
        scheduler.advance(by: .seconds(1))
        #expect(!model.isVisible)
        report(2)
        scheduler.advance(by: .seconds(1))
        #expect(shownLayer?.index == 2)
    }

    @Test func onlyTellsRealChanges() {
        rest(on: 0)
        var changes = 0
        model.onChange = { changes += 1 }
        report(0)
        press(layerKey)
        release(layerKey)
        scheduler.advance(by: .seconds(1))
        #expect(changes == 0)
        model.togglePin()
        report(0)
        #expect(changes == 1)
    }
}

// MARK: - Layers for the next key

extension OverlayModelTests {
    /// `layerKey` turns on layer 1 for the next key, and `second` is the first key of the combo there.
    private mutating func useOneShotLayout(second: Layout.Key = .init()) {
        var keys = [[Layout.Key]](repeating: .init(repeating: .init(), count: Layout.keyCount), count: 2)
        keys[0][24].tap = .init(code: "OSL", layer: 1)
        keys[1][18] = second
        layout = Layout(id: layout.id, title: "", layers: keys.enumerated().map { index, keys in
            .init(index: index, title: "", color: nil, keys: keys)
        }, navigators: [])
    }

    @Test mutating func aLayerForTheNextKeyIsNotTheBase() {
        useOneShotLayout()
        rest(on: 0)
        hold(1)
        release(layerKey)
        scheduler.advance(by: .seconds(5))
        #expect(shownLayer == OverlayLayer(layout: layout, index: 1, base: 0))
        press(comboKeys[0])
        scheduler.advance(by: .milliseconds(50))
        release(comboKeys[0])
        report(0)
        scheduler.advance(by: .seconds(1))
        #expect(!model.isVisible)
    }

    /// The firmware keeps the layer on after a modifier, waiting for the key it goes with.
    @Test(arguments: [nil, "Shift"])
    mutating func aModifierDoesNotUseUpTheLayerForTheNextKey(customLabel: String?) {
        useOneShotLayout(second: .init(tap: .init(code: "KC_LEFT_SHIFT"), customLabel: customLabel))
        rest(on: 0)
        hold(1)
        release(layerKey)
        press(comboKeys[0])
        release(comboKeys[0])
        scheduler.advance(by: .seconds(5))
        #expect(shownLayer == OverlayLayer(layout: layout, index: 1, base: 0))
    }

    @Test mutating func aSecondTapOfItsKeyDoesNotUseUpTheLayerForTheNextKey() {
        useOneShotLayout()
        rest(on: 0)
        hold(1)
        release(layerKey)
        press(layerKey)
        release(layerKey)
        scheduler.advance(by: .seconds(5))
        #expect(shownLayer == OverlayLayer(layout: layout, index: 1, base: 0))
    }

    /// The same layer may also be turned on to stay by a combo, which the layout does not tell.
    @Test mutating func aLayerThatOutlivesTheNextKeyIsTheBase() {
        useOneShotLayout()
        rest(on: 0)
        toggle(to: 1)
        press(comboKeys[0])
        release(comboKeys[0])
        scheduler.advance(by: .seconds(1))
        #expect(!model.isVisible)
        model.togglePin()
        #expect(shownLayer == OverlayLayer(layout: layout, index: 1, base: 1))
    }
}
