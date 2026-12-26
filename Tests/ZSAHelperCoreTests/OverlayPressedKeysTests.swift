import Testing
@testable import ZSAHelperCore

/// The keys and modules that light up on the overlay.
extension OverlayModelTests {
    @Test func lightsUpThePressedKeys() {
        rest(on: 0)
        model.togglePin()
        press(VoyagerGeometry.keys[7].matrix, VoyagerGeometry.keys[38].matrix)
        #expect(model.pressedKeys == [7, 38])
        release(VoyagerGeometry.keys[7].matrix)
        #expect(model.pressedKeys == [38])
        release(VoyagerGeometry.keys[38].matrix)
        #expect(model.pressedKeys.isEmpty)
    }

    @Test func tellsAboutEachChange() {
        rest(on: 0)
        model.togglePin()
        var changes = 0
        model.onChange = { changes += 1 }
        press(VoyagerGeometry.keys[7].matrix)
        #expect(changes == 1)
        release(VoyagerGeometry.keys[7].matrix)
        #expect(changes == 2)
    }

    /// What is typed with the overlay hidden goes nowhere.
    @Test func keepsQuietWhileHidden() {
        rest(on: 0)
        var changes = 0
        model.onChange = { changes += 1 }
        press(VoyagerGeometry.keys[7].matrix)
        #expect(model.pressedKeys.isEmpty)
        #expect(changes == 0)
    }

    @Test func aKeyHeldBeforeShowingIsLit() {
        rest(on: 0)
        hold(1)
        scheduler.advance(by: .seconds(1))
        #expect(shownLayer?.index == 1)
        #expect(model.pressedKeys == [24])
        letGo(to: 0)
        #expect(model.pressedKeys.isEmpty)
    }

    @Test func noKeyStaysLitAfterADisconnection() {
        rest(on: 0)
        model.togglePin()
        press(VoyagerGeometry.keys[7].matrix)
        report(nil, link: .searching)
        #expect(model.pressedKeys.isEmpty)
        rest(on: 0)
        #expect(model.pressedKeys.isEmpty)
    }

    /// The keyboard may lose the release while the Mac sleeps.
    @Test func noKeyStaysLitAfterSleeping() {
        rest(on: 0)
        model.togglePin()
        press(VoyagerGeometry.keys[7].matrix)
        report(nil)
        #expect(model.pressedKeys.isEmpty)
    }

    @Test func doesNotLightUpWhatIsTypedInAPasswordField() {
        var isTypingPassword = true
        model.isTypingPassword = { isTypingPassword }
        rest(on: 0)
        model.togglePin()
        press(VoyagerGeometry.keys[7].matrix)
        #expect(model.pressedKeys.isEmpty)
        #expect(model.isVisible)
        release(VoyagerGeometry.keys[7].matrix)
        isTypingPassword = false
        press(VoyagerGeometry.keys[8].matrix)
        #expect(model.pressedKeys == [8])
    }

    @Test func canBeSwitchedOff() {
        rest(on: 0)
        model.togglePin()
        press(VoyagerGeometry.keys[7].matrix)
        model.settings.lightsUpPressedKeys = false
        #expect(model.pressedKeys.isEmpty)
        model.settings.lightsUpPressedKeys = true
        #expect(model.pressedKeys == [7])
    }

    @Test func theNavigatorIsActiveOnItsLayer() throws {
        let navigator = try #require(layout.navigators.first)
        let layers = [0, 6].map { OverlayLayer(layout: layout, index: $0, base: 0) }
        #expect(layers.map(\.navigators.count) == [1, 1])
        #expect(layers.map { $0.isActive(navigator) } == [false, true])
        let idle = Layout.Navigator(side: .left, kind: .trackball, autoMouseLayer: nil)
        #expect(!layers[1].isActive(idle))
    }
}
