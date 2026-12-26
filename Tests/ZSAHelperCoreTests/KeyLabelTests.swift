import Testing
@testable import ZSAHelperCore

@Suite("Key labels")
struct KeyLabelTests {
    private let layout: Layout
    private let main = 0, nav = 1, sym = 2, system = 3, symNum = 4

    init() throws {
        layout = try Layout(json: Fixture.oryx.data)
    }

    private func label(_ layer: Int, _ key: Int, base: Int = 0) -> KeyLabel {
        layout.label(ofKey: key, onLayer: layer, base: base)
    }

    /// A layout whose layers have one key each.
    private func layout(_ keys: Layout.Key...) -> Layout {
        Layout(id: layout.id, title: "Test", layers: keys.enumerated().map { index, key in
            .init(index: index, title: "L\(index)", color: nil, keys: [key])
        }, navigators: [])
    }

    private func only(_ key: Layout.Key) -> KeyLabel {
        layout(key).label(ofKey: 0, onLayer: 0, base: 0)
    }

    @Test(arguments: [Fixture.oryx, .trackpad, .leftTrackball])
    func knowsEveryKeyOfRealLayouts(fixture: Fixture) throws {
        let layout = try Layout(json: fixture.data)
        for layer in layout.layers {
            for key in 0..<Layout.keyCount {
                let label = layout.label(ofKey: key, onLayer: layer.index, base: 0)
                #expect(label.unknownCodes.isEmpty, "\(layer.title) \(key)")
            }
        }
    }

    @Test func labelsCharacters() {
        #expect(label(main, 7) == KeyLabel(main: "Q", kind: .character))
        #expect(label(sym, 32).main == "<")
        #expect(label(sym, 43).main == "~")
        #expect(label(main, 37) == KeyLabel(main: "\\", kind: .character))
    }

    @Test func showsHeldBehavioursBelow() {
        #expect(label(main, 13) == KeyLabel(main: "A", sub: "⌘", kind: .character))
        #expect(label(main, 16) == KeyLabel(main: "F", sub: "⇧", kind: .character))
        #expect(label(main, 24) == KeyLabel(main: "␣", sub: "▸Nav", kind: .action))
        #expect(only(.init(tap: .init(code: "KC_Z"), hold: .init(code: "ALL_T"))).sub == "⌃⌥⇧⌘")
        #expect(only(.init(hold: .init(code: "MO", layer: 0))) == KeyLabel(main: "▸L0", kind: .layer))
    }

    @Test func prefersCustomLabels() {
        #expect(label(nav, 34) == KeyLabel(main: "Prev Tab", kind: .action))
        #expect(label(symNum, 18) == KeyLabel(main: "€", kind: .character))
    }

    @Test func usesTheMacSymbolsForModifiers() {
        #expect(only(.init(tap: .init(code: "KC_TAB", modifiers: [.shift, .control]))).main == "⌃⇧⇥")
        #expect(only(.init(tap: .init(code: "KC_4", modifiers: [.command, .shift, .option]))).main == "⌥⇧⌘4")
        #expect(only(.init(tap: .init(code: "KC_A", modifiers: .rightOption)))
            == KeyLabel(main: "⌥A", kind: .action))
        #expect(label(main, 12) == KeyLabel(main: "1×⌥", kind: .modifier))
        #expect(only(.init(tap: .init(code: "OSM", modifier: "MOD_LCTL | MOD_LSFT"))).main == "1×⌃⇧")
        #expect(label(sym, 16) == KeyLabel(main: "⇧", kind: .modifier))
    }

    @Test func labelsActions() {
        #expect(label(main, 6).main == "CapsW")
        #expect(label(system, 21) == KeyLabel(main: "Color", kind: .action, color: "#ff0000"))
        #expect(label(system, 31).main == "Flash")
        #expect(label(system, 10).main == "Mute")
        for code in ["KC_MS_BTN1", "KC_BTN1", "MS_BTN1"] {
            #expect(only(.init(tap: .init(code: code))).main == "Click")
        }
        #expect(only(.init(tap: .init(code: "KC_MS_BTN8"))).main == "Button 8")
    }

    @Test func dimsWhatComesFromTheBaseLayer() {
        // Sym has keys at 36 and 37, but it is not below this layer.
        #expect(label(system, 36) == KeyLabel(main: "P", kind: .character, isInherited: true))
        #expect(label(sym, 0) == KeyLabel(main: "Esc", kind: .action, isInherited: true))
        #expect(!label(nav, 13).isInherited)
    }

    @Test func dimsInheritedKeysThatOnlyWorkWhenHeld() {
        let held = layout(.init(tap: .init(code: "KC_NO"), hold: .init(code: "MO", layer: 1)), .init())
        #expect(held.label(ofKey: 0, onLayer: 1, base: 0) == KeyLabel(sub: "▸L1", isInherited: true))
    }

    @Test func fallsThroughTheBaseLayerToTheFirstOne() {
        let transparent = Layout.Key(tap: .init(code: "KC_TRANSPARENT"))
        let three = layout(.init(tap: .init(code: "KC_A")), .init(tap: .init(code: "KC_B")), transparent)
        #expect(three.label(ofKey: 0, onLayer: 2, base: 1).main == "B")
        let through = layout(.init(tap: .init(code: "KC_A")), transparent, .init())
        #expect(through.label(ofKey: 0, onLayer: 2, base: 1)
            == KeyLabel(main: "A", kind: .character, isInherited: true))
        // On the base layer itself every key counts the same.
        #expect(through.label(ofKey: 0, onLayer: 1, base: 1) == KeyLabel(main: "A", kind: .character))
        #expect(layout(transparent).label(ofKey: 0, onLayer: 0, base: 0) == KeyLabel())
    }

    /// `KC_NO` blocks the key: nothing below it works.
    @Test func leavesDisabledKeysEmpty() {
        let blocked = layout(.init(tap: .init(code: "KC_A")), .init(tap: .init(code: "KC_NO")))
        #expect(blocked.label(ofKey: 0, onLayer: 1, base: 0) == KeyLabel())
    }

    @Test func marksTheCapsLockKey() {
        for code in ["KC_CAPS", "KC_CAPS_LOCK", "KC_CAPSLOCK"] {
            #expect(only(.init(tap: .init(code: code))).isCapsLock)
        }
        #expect(only(.init(tap: .init(code: "KC_CAPS"), customLabel: "Lock")).isCapsLock)
        // Drawn as Caps too when it is all the key does.
        #expect(only(.init(hold: .init(code: "KC_CAPS"))).isCapsLock)
        #expect(!only(.init(tap: .init(code: "CW_TOGG"))).isCapsLock)
        #expect(!only(.init(tap: .init(code: "KC_A"), hold: .init(code: "KC_CAPS"))).isCapsLock)
    }

    @Test func findsTheMouseButtons() {
        let layout = layout(
            .init(tap: .init(code: "KC_A")), .init(tap: .init(code: "KC_MS_BTN1")), .init(tap: .init(code: "MS_LEFT"))
        )
        #expect([0, 1, 2].map { layout.isMouseButton(0, onLayer: $0, base: 0) } == [false, true, false])
        // Shown through a transparent key.
        let through = self.layout(.init(tap: .init(code: "MS_BTN2")), .init(tap: .init(code: "KC_TRANSPARENT")))
        #expect(through.isMouseButton(0, onLayer: 1, base: 0))
    }

    @Test func showsTheNameOfUnknownKeycodes() {
        #expect(only(.init(tap: .init(code: "KC_LAUNCHPAD")))
            == KeyLabel(main: "LAUNCHPAD", kind: .action, unknownCodes: ["KC_LAUNCHPAD"]))
    }

    @Test func toleratesLayersAndKeysThatDoNotExist() {
        #expect(label(30, 7) == KeyLabel(main: "Q", kind: .character, isInherited: true))
        #expect(label(main, 99) == KeyLabel())
    }
}
