import Testing
@testable import ZSAHelperCore

/// With the overlay model, which finds the layer the keyboard rests on.
@MainActor
@Suite("Base layer memory")
final class BaseLayerMemoryTests {
    private let scheduler = ManualScheduler()
    private let model: OverlayModel
    private let defaults = MemoryDefaults()
    private var memory: BaseLayerMemory
    /// The fixture has layers 0 to 7: 2 and 3 are only held with a key, 6 is the auto-mouse one, and 1, 4, 5 and
    /// 7 can be turned on to stay.
    private var layout: Layout
    private var isLayoutLoaded = true
    private var status = KeyboardStatus()
    private var asked: [Int] = []
    private let layerKey = MatrixPosition(row: 5, column: 0)

    init() throws {
        layout = try Layout(json: Fixture.trackpad.data)
        model = OverlayModel(scheduler: scheduler)
        memory = BaseLayerMemory(defaults: defaults)
        memory.onReturn = { [weak self] in self?.asked.append($0) }
        model.onChange = { [weak self] in self?.remember() }
    }

    private var state: CurrentLayout.State {
        isLayoutLoaded
            ? .loaded(LoadedLayout(layout: layout, source: .cache, requested: layout.id, refreshProblem: nil))
            : .loading(layout.id)
    }

    private func remember() {
        memory.update(status: status, layout: state, resting: model.restingLayer)
    }

    private func update() {
        model.update(status: status, layout: state)
        remember()
    }

    private func report(_ layer: Int) {
        status.layer = layer
        update()
    }

    private func rest(on layer: Int) {
        report(layer)
        scheduler.advance(by: .seconds(1))
    }

    /// In the order the keyboard answers. Older firmware does not say the layer.
    private func connect(
        layout id: String? = nil, revision: String? = nil, on layer: Int? = 0, protocolVersion: Int = 6
    ) {
        status = KeyboardStatus(link: .connected(name: "Voyager"), protocolVersion: protocolVersion)
        update()
        status.firmware = .oryx(
            layoutID: id ?? layout.id.layout, revisionID: revision ?? layout.id.revision
        )
        update()
        if let layer { report(layer) }
    }

    private func release(_ key: MatrixPosition) {
        model.handle(KeyEvent(key: key, isDown: false))
        scheduler.advance(by: .milliseconds(5))
    }

    private func flash(titles: [String], autoMouse: Int? = nil, oneShot: Int? = nil) {
        let keys = oneShot.map { [Layout.Key(tap: .init(code: "OSL", layer: $0))] } ?? []
        layout = Layout(
            id: layout.id, title: layout.title,
            layers: titles.enumerated().map { .init(index: $0, title: $1, color: nil, keys: keys) },
            navigators: [.init(side: .right, kind: .trackpad, autoMouseLayer: autoMouse)]
        )
    }

    private func unplug() {
        status = KeyboardStatus(link: .searching)
        update()
    }

    @Test func bringsBackTheLayerOncePerConnection() {
        connect()
        rest(on: 4)
        #expect(asked.isEmpty)
        unplug()
        connect()
        #expect(asked == [4])
        rest(on: 4)
        rest(on: 0)
        #expect(asked == [4])
    }

    @Test func remembersAfterRestartingTheApp() {
        connect()
        rest(on: 4)
        unplug()
        memory = BaseLayerMemory(defaults: defaults)
        memory.onReturn = { [weak self] in self?.asked.append($0) }
        connect()
        #expect(asked == [4])
    }

    @Test func respectsGoingBackToTheFirstLayer() {
        connect()
        rest(on: 4)
        rest(on: 0)
        unplug()
        connect()
        #expect(asked.isEmpty)
    }

    @Test func respectsTheLayerTheKeyboardIsOn() {
        connect()
        rest(on: 4)
        unplug()
        connect(on: 7)
        scheduler.advance(by: .seconds(1))
        #expect(asked.isEmpty)
        unplug()
        connect()
        #expect(asked == [7])
    }

    /// Nothing happens if the keyboard ignores the command, and the layer is not forgotten.
    @Test func anUnansweredCommandDoesNotLoseTheLayer() {
        connect()
        rest(on: 4)
        unplug()
        connect()
        scheduler.advance(by: .seconds(5))
        unplug()
        connect()
        #expect(asked == [4, 4])
        // From here on the user decides.
        rest(on: 4)
        rest(on: 0)
        unplug()
        connect()
        #expect(asked == [4, 4])
    }

    @Test func forgetsHeldAndAutoMouseLayers() {
        connect()
        rest(on: 4)
        model.handle(KeyEvent(key: layerKey, isDown: true))
        rest(on: 1)
        model.handle(KeyEvent(key: layerKey, isDown: false))
        rest(on: 4)
        rest(on: 6)
        unplug()
        connect()
        #expect(asked == [4])
    }

    @Test func waitsForTheLayout() {
        connect()
        rest(on: 4)
        unplug()
        isLayoutLoaded = false
        connect()
        scheduler.advance(by: .seconds(2))
        #expect(asked.isEmpty)
        isLayoutLoaded = true
        update()
        #expect(asked == [4])
    }

    @Test func doesNotInterruptAKeyboardUsedBeforeItsLayoutLoads() {
        connect()
        rest(on: 4)
        unplug()
        isLayoutLoaded = false
        connect()
        rest(on: 7)
        rest(on: 0)
        isLayoutLoaded = true
        update()
        #expect(asked.isEmpty)
    }

    /// For example, moving the Navigator while the app opens at login.
    @Test(arguments: [true, false])
    func waitsForATemporaryLayerToEnd(isLayoutLoadedAtFirst: Bool) {
        connect()
        rest(on: 4)
        unplug()
        isLayoutLoaded = isLayoutLoadedAtFirst
        connect(on: 6)
        scheduler.advance(by: .seconds(1))
        isLayoutLoaded = true
        update()
        #expect(asked.isEmpty)
        report(0)
        #expect(asked == [4])
    }
}

// MARK: - Connecting while the keyboard is in use

extension BaseLayerMemoryTests {
    /// The keyboard does not tell about keys that were already pressed when it connected.
    @Test(arguments: [true, false])
    func waitsForALayerHeldSinceBeforeConnecting(isLayoutLoadedAtFirst: Bool) {
        connect()
        rest(on: 4)
        unplug()
        isLayoutLoaded = isLayoutLoadedAtFirst
        connect(on: 2)
        scheduler.advance(by: .seconds(1))
        isLayoutLoaded = true
        update()
        release(layerKey)
        report(0)
        #expect(asked == [4])
        unplug()
        connect()
        #expect(asked == [4, 4])
    }

    @Test(arguments: [true, false])
    func neverRemembersALayerHeldSinceBeforeConnecting(isLayoutLoadedAtFirst: Bool) {
        connect()
        rest(on: 4)
        unplug()
        isLayoutLoaded = isLayoutLoadedAtFirst
        connect(on: 2)
        scheduler.advance(by: .seconds(1))
        isLayoutLoaded = true
        update()
        // The Navigator, over it, comes and goes.
        report(6)
        rest(on: 2)
        // The connection ends with the key still held.
        unplug()
        connect()
        #expect(asked == [4])
    }

    @Test func aOneShotLayerUsedBeforeTheLayoutLoadsDoesNotCount() {
        flash(titles: ["Base", "Num", "Once"], oneShot: 2)
        connect()
        rest(on: 1)
        unplug()
        isLayoutLoaded = false
        connect()
        rest(on: 2)
        rest(on: 0)
        isLayoutLoaded = true
        update()
        #expect(asked == [1])
    }

    @Test func respectsAKeyboardUsedBeforeItsLayoutLoadsWithTheNavigatorOn() {
        connect()
        rest(on: 4)
        unplug()
        isLayoutLoaded = false
        connect()
        rest(on: 7)
        rest(on: 0)
        rest(on: 6)
        isLayoutLoaded = true
        update()
        report(0)
        #expect(asked.isEmpty)
    }

    /// Only the release of the key of a layer ends it.
    @Test func aLetterHeldSinceBeforeConnectingChangesNothing() {
        connect(on: 7)
        scheduler.advance(by: .seconds(1))
        release(layerKey)
        scheduler.advance(by: .seconds(1))
        rest(on: 0)
        #expect(asked.isEmpty)
        unplug()
        connect()
        #expect(asked.isEmpty)
    }

    @Test(arguments: [4, 5])
    func leavesFirmwareThatDoesNotSayItsLayerAlone(protocolVersion: Int) {
        connect()
        rest(on: 4)
        unplug()
        connect(on: nil, protocolVersion: protocolVersion)
        scheduler.advance(by: .seconds(60))
        model.handle(KeyEvent(key: layerKey, isDown: true))
        rest(on: 1)
        release(layerKey)
        rest(on: 0)
        #expect(asked.isEmpty)
    }

    /// The layout of an older revision does not tell where the layers are now.
    @Test func waitsForTheLayoutOfTheFlashedRevision() {
        connect()
        rest(on: 4)
        unplug()
        connect(revision: "newer")
        scheduler.advance(by: .seconds(1))
        #expect(asked.isEmpty)
        rest(on: 3)
        unplug()
        connect()
        #expect(asked == [4])
    }

    /// The failure is told while the layer is being asked for.
    @Test func aFailureDoesNotLoseTheLayer() {
        connect()
        rest(on: 4)
        unplug()
        isLayoutLoaded = false
        connect()
        scheduler.advance(by: .seconds(1))
        memory.onReturn = { [weak self] _ in self?.unplug() }
        isLayoutLoaded = true
        update()
        memory.onReturn = { [weak self] in self?.asked.append($0) }
        connect()
        #expect(asked == [4])
    }
}

// MARK: - With other layouts and settings

extension BaseLayerMemoryTests {
    /// The layout of the last keyboard is still there when another one connects.
    @Test func keepsEachLayoutApart() {
        connect()
        rest(on: 4)
        unplug()
        connect(layout: "other")
        scheduler.advance(by: .seconds(1))
        #expect(asked.isEmpty)
        unplug()
        connect()
        #expect(asked == [4])
    }

    /// Flashing a new revision may move, rename or take layers away.
    @Test func followsALayerThatMoves() {
        connect()
        rest(on: 4)
        unplug()
        flash(titles: ["Base", "Num", "Nav"])
        connect()
        #expect(asked == [1])
    }

    @Test(arguments: [["Base", "Nav"], ["Base", "Nav", "SymL", "SymR", "Numbers"], ["Base", "Num", "Num"]])
    func leavesTheKeyboardAloneWithoutThatLayer(titles: [String]) {
        connect()
        rest(on: 4)
        unplug()
        flash(titles: titles)
        connect()
        #expect(asked.isEmpty)
    }

    @Test func neverTurnsOnALayerThatIsNowOfTheNavigator() {
        connect()
        rest(on: 4)
        unplug()
        flash(titles: ["Base", "Num"], autoMouse: 1)
        connect()
        #expect(asked.isEmpty)
    }

    @Test func canBeSwitchedOff() {
        connect()
        rest(on: 4)
        unplug()
        memory.isOn = false
        connect()
        #expect(asked.isEmpty)
        // Switching it on does not move a keyboard in use.
        memory.isOn = true
        rest(on: 0)
        #expect(asked.isEmpty)
    }

    /// The base layer chosen in the settings is about the overlay, not about the keyboard.
    @Test func doesNotDependOnTheChosenBaseLayer() {
        model.settings.setBaseLayer(2, in: layout.id)
        connect()
        rest(on: 4)
        unplug()
        connect()
        #expect(asked == [4])
    }
}
