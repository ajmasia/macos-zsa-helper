import Foundation
import Testing
@testable import ZSAHelperCore

@Suite("Keys of the keyboard for a shortcut")
struct KeyRoutesTests {
    private typealias Key = Layout.Key
    private typealias Action = Layout.Action

    /// Index in Oryx order: A 13, S 14, Space 24, H 38, ; 42, Enter 51.
    private static let base: [Int: Key] = [
        1: Key(tap: Action(code: "KC_1")), 2: Key(tap: Action(code: "KC_2")),
        13: Key(tap: Action(code: "KC_A"), hold: Action(code: "KC_LEFT_GUI")),
        14: Key(tap: Action(code: "KC_S"), hold: Action(code: "KC_LEFT_SHIFT")),
        24: Key(tap: Action(code: "KC_SPACE"), hold: Action(code: "MO", layer: 1)),
        38: Key(tap: Action(code: "KC_H")),
        42: Key(tap: Action(code: "KC_SCLN"), hold: Action(code: "KC_RIGHT_GUI")),
        51: Key(tap: Action(code: "KC_ENTER")),
    ]

    private static let navigation: [Int: Key] = [
        13: Key(hold: Action(code: "KC_RIGHT_GUI")),
        15: Key(tap: Action(code: "KC_LEFT_CTRL", modifiers: .option)),
        38: Key(tap: Action(code: "KC_LEFT"), hold: Action(code: "KC_HOME"), doubleTap: Action(code: "KC_F13")),
        39: Key(tap: Action(code: "KC_LBRC", modifiers: .command)),
        40: Key(tap: Action(code: "KC_PGDN")),
        51: Key(tap: Action(code: "KC_4", modifiers: [.command, .shift], rightModifiers: .shift)),
    ]

    private static func routes(
        base: [Int: Key] = base, combos: [Layout.Combo]? = nil, on layer: Int = 0
    ) -> KeyRoutes {
        let layers = [base, navigation].enumerated().map { index, keys in
            Layout.Layer(index: index, title: "L\(index)", color: nil, keys: (0..<Layout.keyCount).map {
                keys[$0] ?? Key()
            })
        }
        return KeyRoutes(layout: Layout(
            id: RevisionID(layout: "a", revision: "b")!, title: "Test", layers: layers, navigators: [], combos: combos
        ), base: layer)
    }

    private func route(_ written: String, anySide: Bool = false, with routes: KeyRoutes = routes()) throws -> String? {
        routes.route(for: try #require(KeyCombination(written: written)), anySide: anySide)
    }

    @Test("On the base layer, on another one, and with modifiers that are held", arguments: [
        ("a", "A"), ("cmd h", "A + H"), ("shift cmd h", "A + S + H"), ("left", "Space + H"),
        ("right cmd left", "Space + A + H"), ("cmd right cmd [", "Space + A + VOID"),
        ("ctrl alt left", "Space + VOID + H"), ("cmd left", "A + Space + H"), ("pagedown", "Space + VOID"),
    ])
    func routes(written: String, keys: String) throws {
        // The keys without a name on the base layer are called by their place.
        let found = try route(written)?.replacing(/(Left|Right) half, row \d, column \d/, with: "VOID")
        #expect(found == keys)
    }

    @Test("What a key does when held or tapped twice says so")
    func otherWays() throws {
        #expect(try route("home") == "Space + hold H")
        #expect(try route("f13") == "Space + H twice")
    }

    @Test("The symbols with Shift are the shortcut with Shift")
    func shiftedSymbols() throws {
        let routes = Self.routes(base: Self.base.merging([3: Key(tap: Action(code: "KC_QUES"))]) { $1 })
        #expect(try route("cmd shift /", with: routes) == "A + ?")
        #expect(try route("cmd ?", with: routes) == "A + ?")
    }

    @Test("Every way into a layer counts, as one of them may be on the key that is needed")
    func twoWaysIn() throws {
        let layerKey = Key(tap: Action(code: "KC_BSPC"), hold: Action(code: "MO", layer: 1))
        let routes = Self.routes(base: Self.base.merging([50: layerKey]) { $1 })
        #expect(try route("left", with: routes) == "Space + H")
        #expect(try route("cmd space", with: routes) == "A + Space")
        // On that layer, Space is transparent only for the one who holds the other key.
        let combo = Self.routes(base: Self.base.merging([50: layerKey]) { $1 }, combos: [
            Layout.Combo(keys: [24, 38], layer: 1, action: Action(code: "KC_F20")),
        ])
        #expect(try route("f20", with: combo) == "⌫ + Space and H at once")
    }

    @Test("The fewest keys are chosen, wherever they are")
    func fewest() throws {
        let both = Key(tap: Action(code: "KC_D"), hold: Action(code: "KC_LEFT_GUI", modifiers: .shift))
        let direct = Key(tap: Action(code: "KC_H", modifiers: [.command, .shift]))
        #expect(try route("cmd shift h", with: Self.routes(base: Self.base.merging([15: both]) { $1 })) == "D + H")
        #expect(try route("cmd shift h", with: Self.routes(
            base: Self.base.merging([15: both, 20: direct]) { $1 }
        )) == "⇧⌘H")
    }

    @Test("A combo made for a shortcut goes before a modifier and a key")
    func comboFirst() throws {
        let combo = Layout.Combo(keys: [1, 2], layer: 0, action: Action(code: "KC_H", modifiers: .command))
        #expect(try route("cmd h", with: Self.routes(combos: [combo])) == "1 and 2 at once")
        #expect(try route("cmd shift h", with: Self.routes(combos: [combo])) == "A + S + H")
    }

    @Test("Other keys are called as in the shortcuts", arguments: [
        ("KC_INSERT", "Insert"), ("KC_AUDIO_VOL_UP", "Vol +"), ("KC_KP_1", "Keypad 1"), ("KC_P1", "Keypad 1"),
        ("KC_KP_ASTERISK", "Keypad *"), ("KC_PPLS", "Keypad +"), ("KC_PENT", "⌅"), ("KC_PAUSE", "Pause"),
    ])
    func names(code: String, key: String) {
        let routes = Self.routes(base: Self.base.merging([20: Key(tap: Action(code: code))]) { $1 })
        #expect(routes.route(for: KeyCombination(.command, key), anySide: false)?.hasPrefix("A + ") == true)
    }

    @Test("One-shot modifiers, keys tapped and held, and modifiers that overlap")
    func moreActions() throws {
        let routes = Self.routes(base: Self.base.merging([
            20: Key(tap: Action(code: "OSM", modifier: "MOD_LCTL | MOD_LSFT")),
            21: Key(tap: Action(code: "KC_C"), tapHold: Action(code: "KC_F15")),
            22: Key(tap: Action(code: "KC_LCBR")),
        ]) { $1 })
        #expect(try route("ctrl shift c", with: routes) == "1×⌃⇧ + C")
        #expect(try route("f15", with: routes) == "C twice, holding it")
        #expect(try route("ctrl shift [", with: routes) == "1×⌃⇧ + {")
    }

    @Test("A key of a lower layer does nothing under a higher one that has it")
    func nestedLayers() throws {
        func layer(_ index: Int, _ keys: [Int: Key]) -> Layout.Layer {
            .init(index: index, title: "L\(index)", color: nil, keys: (0..<Layout.keyCount).map { keys[$0] ?? Key() })
        }
        let routes = KeyRoutes(layout: Layout(id: RevisionID(layout: "a", revision: "b")!, title: "Test", layers: [
            layer(0, [0: Key(tap: Action(code: "KC_A"), hold: Action(code: "MO", layer: 2))]),
            layer(1, [5: Key(tap: Action(code: "KC_F5")), 6: Key(tap: Action(code: "KC_F6"))]),
            layer(2, [
                1: Key(tap: Action(code: "KC_B"), hold: Action(code: "MO", layer: 1)),
                5: Key(tap: Action(code: "KC_F9")),
            ]),
        ], navigators: []), base: 0)
        #expect(try route("f9", with: routes) != nil)
        #expect(try route("f5", with: routes) == nil)
        #expect(try route("f6", with: routes) != nil)
    }

    @Test("Two layers away: a modifier of the one in the middle, and a longer way that is not chosen")
    func twoLayersAway() throws {
        func routes(base: [Int: Key]) -> KeyRoutes {
            let layers: [[Int: Key]] = [
                base,
                [13: Key(tap: Action(code: "KC_LEFT_GUI")), 51: Key(tap: Action(code: "MO", layer: 2))],
                [
                    13: Key(tap: Action(code: "KC_X")), 38: Key(tap: Action(code: "KC_F5")),
                    42: Key(tap: Action(code: "KC_H", modifiers: .command)),
                ],
            ]
            return KeyRoutes(layout: Layout(
                id: RevisionID(layout: "a", revision: "b")!, title: "Test",
                layers: layers.enumerated().map { index, keys in
                    let all = (0..<Layout.keyCount).map { keys[$0] ?? Key() }
                    return .init(index: index, title: "L\(index)", color: nil, keys: all)
                }, navigators: []
            ), base: 0)
        }
        #expect(try route("shift f5", with: routes(base: Self.base)) == "Space + ↩ + S + H")
        #expect(try route("cmd h", with: routes(base: Self.base)) == "A + H")
        let name = VoyagerGeometry.name(ofKey: 13)
        let middleOnly = routes(base: Self.base.filter { $0.key != 13 })
        #expect(try route("cmd f5", with: middleOnly) == "Space + \(name) + ↩ + H")
    }

    @Test("macOS takes Scroll Lock as F14, and Karabiner does not")
    func pcKeys() throws {
        let routes = Self.routes(base: Self.base.merging([20: Key(tap: Action(code: "KC_SCRL"))]) { $1 })
        #expect(try route("cmd f14", anySide: true, with: routes) == "; + ScrLk")
        #expect(try route("cmd f14", with: routes) == nil)
    }

    @Test("Keys that only Karabiner takes: a modifier alone and several at once")
    func onlyKarabiner() {
        let routes = Self.routes()
        #expect(routes.route(for: KeyCombination([], "Right Command"), anySide: false) == "hold ;")
        #expect(routes.route(for: KeyCombination([], "A + H"), anySide: false) == "A and H at once")
        #expect(routes.route(for: KeyCombination(.shift, "A + H"), anySide: false) == "S + A and H at once")
        #expect(routes.route(for: KeyCombination([], "A + F5"), anySide: false) == nil)
    }

    @Test("The names of Karabiner are those of the layout, and are found by their words", arguments: [
        ("print_screen", "KC_PSCR", "print"), ("scroll_lock", "KC_SCRL", "scroll"),
        ("application", "KC_APP", "application"), ("keypad_num_lock", "KC_NUM_LOCK", "lock"),
        ("volume_increment", "KC_AUDIO_VOL_UP", "volume"), ("display_brightness_increment", "KC_BRIU", "brightness"),
        ("keypad_asterisk", "KC_KP_ASTERISK", "asterisk"), ("button4", "KC_MS_BTN4", "button"),
    ])
    func karabinerNames(name: String, code: String, word: String) {
        let keys = KeyCombination(.command, KeyNames.karabiner(name))
        let routes = Self.routes(base: Self.base.merging([20: Key(tap: Action(code: code))]) { $1 })
        #expect(routes.route(for: keys, anySide: false)?.hasPrefix("A + ") == true)
        #expect(ShortcutItem(name: "Test", keys: keys).matches(word))
    }

    @Test("What the layout cannot type has no keys", arguments: ["f5", "fn h", "ctrl h", "right alt h"])
    func none(written: String) throws {
        #expect(try route(written) == nil)
        #expect(try route(written, anySide: true) == nil)
    }

    @Test("A side only matters when it is told apart")
    func sides() throws {
        let rightKeys = Self.base.filter { $0.key != 13 }.merging([
            14: Key(tap: Action(code: "KC_S"), hold: Action(code: "KC_RIGHT_SHIFT")),
        ]) { $1 }
        let rightOnly = Self.routes(base: Self.base.filter { $0.key != 13 })
        #expect(try route("cmd h", with: rightOnly) == nil)
        #expect(try route("cmd h", anySide: true, with: rightOnly) == "; + H")
        // The one wanted on the right stays there, and the other may be on any.
        let bothRight = Self.routes(base: rightKeys)
        #expect(try route("right cmd shift h", anySide: true, with: bothRight) == "S + ; + H")
        let leftOnly = Self.routes(base: Self.base.filter { $0.key != 42 })
        #expect(try route("right cmd h", anySide: true, with: leftOnly) == nil)
        // Its Shift is the right one.
        #expect(try route("cmd shift 4") == nil)
        #expect(try route("cmd shift 4", anySide: true) == "Space + ↩")
    }

    @Test("A combo is told from holding one of its keys")
    func combos() throws {
        let combo = Layout.Combo(keys: [24, 51], layer: 0, action: Action(code: "KC_F18"))
        let other = Layout.Combo(keys: [1, 2], layer: 5, action: Action(code: "KC_F19"))
        let routes = Self.routes(combos: [combo, other])
        #expect(try route("f18", with: routes) == "Space and ↩ at once")
        #expect(try route("f19", with: routes) == nil)
    }

    @Test("A key is never used twice")
    func sameKey() throws {
        // A is the only one with Command.
        let routes = Self.routes(base: Self.base.filter { $0.key != 42 })
        #expect(try route("cmd a", with: routes) == nil)
        #expect(try route("cmd space", with: routes) == "A + Space")
    }

    @Test("Runs show both ends, and the ones of a layer of Karabiner nothing")
    func lines() {
        let run = ShortcutItem.joiningRuns((1...2).map {
            ShortcutItem(name: "Tabs", keys: KeyCombination(.command, String($0)))
        })
        #expect(run[0].route(with: Self.routes(), anySide: false) == "A + 1 – A + 2")
        let inLayer = ShortcutItem(name: "Any", keys: KeyCombination([], "H"), note: "(while hyper is on)")
        #expect(inLayer.route(with: Self.routes(), anySide: false) == nil)
    }

    @Test("Real layouts can be read", arguments: [Fixture.oryx, .trackpad, .leftTrackball])
    func realLayouts(fixture: Fixture) throws {
        let routes = KeyRoutes(layout: try Layout(json: fixture.data), base: 0)
        #expect(try route("a", with: routes) != nil)
    }
}

@Suite("Combos of a layout")
struct ComboTests {
    private func combos(_ value: Any) throws -> [Layout.Combo]? {
        try Layout(json: Fixture.revision(["combos": value])).combos
    }

    @Test("They are read from Oryx, without the damaged ones")
    func reads() throws {
        let trigger: [String: Any] = ["tap": ["code": "KC_F18"]]
        #expect(try combos([
            ["keyIndices": [24, 51], "layerIdx": 1, "trigger": trigger],
            ["keyIndices": [24], "layerIdx": 1, "trigger": trigger],
            ["keyIndices": [24, 99], "layerIdx": 1, "trigger": trigger],
            ["keyIndices": [24, 51], "layerIdx": 1],
        ]) == [Layout.Combo(keys: [24, 51], layer: 1, action: Layout.Action(code: "KC_F18"))])
        #expect(try combos(NSNull()) == [])
        #expect(try Layout(json: Fixture.keymapp.data).combos == nil)
    }

    @MainActor
    @Test("A copy without them is shown at once and completed from Oryx, and nobody is told if that fails")
    func completes() async throws {
        let id = try #require(RevisionID(layout: "aOa9o", revision: "nlzDl9"))
        let old = try Fixture.keymapp.data
        for isOnline in [true, false] {
            let sources = FakeSources(.init(cache: [id: old], oryx: isOnline ? try Fixture.oryx.data : nil))
            let layout = CurrentLayout(loader: sources.loader)
            var seen: [LoadedLayout.Source] = []
            var failures = 0
            layout.onChange = { if case .loaded(let loaded) = layout.state { seen.append(loaded.source) } }
            layout.onFailure = { _ in failures += 1 }
            layout.keyboardRuns(.oryx(layoutID: "aOa9o", revisionID: "nlzDl9"))
            await layout.task?.value
            #expect(seen == (isOnline ? [.cache, .oryx] : [.cache]))
            #expect(failures == 0)
            #expect(sources.contents.withLock { $0.downloads } == 1)
        }
    }

    @MainActor
    @Test("They are asked for again when the network returns")
    func networkReturns() async throws {
        let id = try #require(RevisionID(layout: "aOa9o", revision: "nlzDl9"))
        let sources = FakeSources(.init(cache: [id: try Fixture.keymapp.data]))
        let layout = CurrentLayout(loader: sources.loader)
        layout.keyboardRuns(.oryx(layoutID: "aOa9o", revisionID: "nlzDl9"))
        await layout.task?.value
        #expect(layout.state.layout?.combos == nil)
        let online = try Fixture.oryx.data
        sources.contents.withLock { $0.oryx = online }
        layout.networkReturned()
        await layout.task?.value
        #expect(layout.state.layout?.combos == [])
        layout.networkReturned()
        await layout.task?.value
        #expect(sources.contents.withLock { $0.downloads } == 2)
    }
}
