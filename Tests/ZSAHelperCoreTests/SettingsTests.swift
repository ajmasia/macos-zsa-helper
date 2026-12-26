import Foundation
import Testing
@testable import ZSAHelperCore

@Suite("Settings")
struct SettingsTests {
    private let layout: RevisionID
    private let other: RevisionID

    init() throws {
        layout = try revision("nlzDl9")
        other = try revision("nlzDl9", layout: "other")
    }

    private func decode(_ json: String) throws -> Settings {
        try JSONDecoder().decode(Settings.self, from: Data(json.utf8))
    }

    @Test func startsLikeTheSpec() {
        let settings = Settings()
        #expect(settings.showsAutomatically)
        #expect(settings.showDelay == 150)
        #expect(settings.hideDelay == 300)
        #expect(settings.pinShortcut?.title == "⌃⌥⌘K")
        #expect(settings.listShortcut?.title == "⌃⌥⌘/")
        #expect(settings.menuBarStyle == .icon)
        #expect(settings.lightsUpPressedKeys)
        #expect(settings.bringsBackBaseLayer)
        #expect(settings.hidesForScreenshots)
        #expect(settings.position == .preset(.bottomCenter))
        #expect(settings.screen == nil)
        #expect(!settings.movesByDragging)
        #expect(!settings.showsKeysOnly)
        #expect(!settings.isQuiet(1, in: layout))
        #expect(settings.baseLayer(in: layout) == nil)
    }

    @Test func survivesARestart() throws {
        let store = SettingsStore(defaults: MemoryDefaults())
        #expect(store.load() == Settings())

        var settings = Settings()
        settings.showsAutomatically = false
        settings.showDelay = 0
        settings.hideDelay = 1000
        settings.pinShortcut = KeyShortcut(keyCode: 97, key: "F6", modifiers: [])
        settings.opacity = 0.5
        settings.scale = 1.5
        settings.menuBarStyle = .iconAndLayer
        settings.lightsUpPressedKeys = false
        settings.bringsBackBaseLayer = false
        settings.hidesForScreenshots = false
        settings.position = .dragged(.init(x: 0.25, y: 0.75))
        settings.screen = OverlayScreen(id: "B", name: "Desk")
        settings.movesByDragging = true
        settings.showsKeysOnly = true
        settings.setQuiet(true, layer: 7, in: layout)
        settings.setBaseLayer(1, in: layout)
        settings.setPeekKey(38, in: layout)
        settings.peekTime = 5
        store.save(settings)
        #expect(store.load() == settings)

        settings.pinShortcut = nil
        settings.listShortcut = nil
        store.save(settings)
        #expect(store.load().pinShortcut == nil)
        #expect(store.load().listShortcut == nil)
    }

    @Test func keepsQuietLayersPerLayout() throws {
        var settings = Settings()
        settings.setQuiet(true, layer: 7, in: layout)
        #expect(settings.isQuiet(7, in: layout))
        #expect(try settings.isQuiet(7, in: revision("newer1")))
        #expect(!settings.isQuiet(6, in: layout))
        #expect(!settings.isQuiet(7, in: other))
        settings.setQuiet(false, layer: 7, in: layout)
        #expect(settings == Settings())
    }

    @Test func keepsTheBaseLayerPerLayout() {
        var settings = Settings()
        settings.setBaseLayer(1, in: layout)
        #expect(settings.baseLayer(in: layout) == 1)
        #expect(settings.baseLayer(in: other) == nil)
        settings.setBaseLayer(nil, in: layout)
        #expect(settings == Settings())
    }

    @Test func keepsThePeekKeyPerLayout() throws {
        var settings = Settings()
        #expect(settings.peekKey(in: layout) == nil)
        #expect(settings.peekTime == 3)
        settings.setPeekKey(38, in: layout)
        #expect(settings.peekKey(in: layout) == 38)
        #expect(settings.peekKey(in: other) == nil)
        settings.setPeekKey(nil, in: layout)
        #expect(settings == Settings())
        settings.setPeekKey(52, in: layout)
        #expect(settings.peekKey(in: layout) == nil)
    }

    @Test func staysInRange() throws {
        var settings = Settings()
        settings.peekTime = 0
        #expect(settings.peekTime == 1)
        #expect(try decode(#"{"peekTime": 99}"#).peekTime == 10)
        settings.showDelay = -5
        settings.hideDelay = 5000
        settings.opacity = 0
        settings.scale = 9
        #expect(settings.showDelay == 0)
        #expect(settings.hideDelay == 1000)
        #expect(settings.opacity == 0.3)
        #expect(settings.scale == 2)
        #expect(try decode(#"{"showDelay": 5000, "opacity": 0}"#).showDelay == 1000)
        #expect(try decode(#"{"showDelay": 5000, "opacity": 0}"#).opacity == 0.3)
    }

    @Test func damagedFieldsDoNotLoseTheOthers() throws {
        let settings = try decode(#"{"showDelay": "soon", "menuBarStyle": "neon", "hideDelay": 500, "scale": null}"#)
        var expected = Settings()
        expected.hideDelay = 500
        #expect(settings == expected)
    }

    @Test func remembersWhereTheOverlayIsDropped() {
        let laptop = OverlayScreen(id: "A", name: "Laptop")
        let desk = OverlayScreen(id: "B", name: "Desk")
        let place = OverlayPosition.Place(x: 0.25, y: 0.75)
        var settings = Settings()
        #expect(settings.hasDefaultPosition)
        settings.overlayDropped(at: place, on: nil)
        #expect(settings.position == .dragged(place))
        #expect(settings.screen == nil)
        #expect(!settings.hasDefaultPosition)
        settings.overlayDropped(at: place, on: desk)
        #expect(settings.screen == desk)
        // While the desk one is not connected, it shows on another and is moved there.
        settings.overlayDropped(at: place, on: nil)
        #expect(settings.screen == desk)
        settings.overlayDropped(at: place, on: laptop)
        #expect(settings.screen == laptop)
        settings.resetPosition()
        #expect(settings == Settings())
    }

    @Test func aDamagedPositionIsTheUsualOne() throws {
        #expect(try decode(#"{"position": "nowhere", "screen": 3}"#) == Settings())
    }

    @Test func shortcutsNeedAModifier() {
        #expect(KeyShortcut(keyCode: 40, key: "K", modifiers: []) == nil)
        #expect(KeyShortcut(keyCode: 40, key: "K", modifiers: .shift) == nil)
        #expect(KeyShortcut(keyCode: 40, key: "", modifiers: .command) == nil)
        #expect(KeyShortcut(keyCode: 40, key: "K", modifiers: [.shift, .command])?.title == "⇧⌘K")
        #expect(KeyShortcut(keyCode: 97, key: "F6", modifiers: [])?.title == "F6")
    }
}
