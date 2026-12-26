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
    }

    @Test("What the layout cannot type has no keys", arguments: ["f5", "fn h", "ctrl h", "right alt h"])
    func none(written: String) throws {
        #expect(try route(written) == nil)
        #expect(try route(written, anySide: true) == nil)
    }

    @Test("A side only matters when it is told apart")
    func sides() throws {
        let rightOnly = Self.routes(base: Self.base.filter { $0.key != 13 })
        #expect(try route("cmd h", with: rightOnly) == nil)
        #expect(try route("cmd h", anySide: true, with: rightOnly) == "; + H")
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
}
