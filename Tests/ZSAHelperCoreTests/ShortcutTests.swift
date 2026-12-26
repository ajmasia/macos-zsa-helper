import Foundation
import Testing
@testable import ZSAHelperCore

private func item(_ name: String, _ modifiers: KeyCombination.Modifiers, _ key: String) -> ShortcutItem {
    ShortcutItem(name: name, keys: KeyCombination(modifiers, key))
}

@Suite("Key combinations")
struct KeyCombinationTests {
    @Test("They read as in the menus of macOS")
    func titles() {
        #expect(KeyCombination([.command, .control, .option], "K").title == "⌃⌥⌘K")
        #expect(KeyCombination([], "F11").title == "F11")
        #expect(KeyCombination([.function, .control], "←").title == "fn ⌃ ←")
        #expect(KeyCombination([.rightCommand, .control], "⇥").title == "⌃ right ⌘ ⇥")
        #expect(KeyCombination([.command, .rightCommand], "[").title == "⌘ right ⌘ [")
    }
}

@Suite("Shortcuts of macOS")
struct MacShortcutsTests {
    private func title(_ name: String, saved: [String: Any]?) -> String? {
        MacShortcuts.main(saved: saved).first { $0.name == name }?.title
    }

    private func changed(_ enabled: Bool, _ parameters: [Int]? = nil) -> [String: Any] {
        var entry: [String: Any] = ["enabled": enabled]
        entry["value"] = parameters.map { ["type": "standard", "parameters": $0] }
        return entry
    }

    @Test("Without changes, they are the usual ones", arguments: [
        ("Show Spotlight search", "⌘Space"), ("Mission Control", "⌃↑"), ("Tile Left Half", "fn ⌃ ←"),
        ("Lock Screen", "⌃⌘Q"),
    ])
    func usual(name: String, keys: String) {
        #expect(title(name, saved: nil) == keys)
        #expect(title(name, saved: [:]) == keys)
    }

    @Test("The ones switched off are not shown")
    func off() {
        #expect(title("Show Spotlight search", saved: ["64": changed(false, [65535, 49, 1_048_576])]) == nil)
        #expect(title("Switch to Desktop 1", saved: nil) == nil)
    }

    @Test("The ones changed show their new keys")
    func keys() {
        #expect(title("Show Spotlight search", saved: ["64": changed(true, [107, 40, 786_432])]) == "⌃⌥K")
        #expect(title("Switch to Desktop 1", saved: ["118": changed(true, [65535, 18, 262_144])]) == "⌃1")
        #expect(title("Mission Control", saved: ["32": changed(true)]) == "⌃↑")
    }

    @Test("Fn is only shown when it has to be held")
    func function() {
        #expect(title("Previous desktop", saved: ["79": changed(true, [65535, 123, 8_650_752])]) == "⌃←")
        #expect(title("Tile Left Half", saved: ["240": changed(true, [65535, 123, 8_650_752])]) == "fn ⌃ ←")
        #expect(title("Tile Left Half", saved: ["240": changed(true, [65535, 123, 9_175_040])]) == "⌃⌥←")
        #expect(title("Show Spotlight search", saved: ["64": changed(true, [32, 49, 8_388_608])]) == "fn Space")
    }

    @Test("Damaged values leave the usual ones", arguments: [[], [1], [65535, 65535, 0]])
    func damaged(parameters: [Int]) {
        #expect(title("Mission Control", saved: ["32": changed(true, parameters)]) == "⌃↑")
        #expect(title("Mission Control", saved: ["32": "broken"]) == "⌃↑")
    }
}

@Suite("Shortcuts of Karabiner")
struct KarabinerShortcutsTests {
    private func items(_ rules: String) throws -> [ShortcutItem] {
        let json = """
            {"profiles": [
                {"name": "Other", "complex_modifications": {"rules": [{"description": "Not this", "manipulators": [
                    {"from": {"key_code": "x", "modifiers": {"mandatory": ["command"]}}, "to": []}]}]}},
                {"name": "Mine", "selected": true, "complex_modifications": {"rules": [\(rules)]}}
            ]}
            """
        return try KarabinerShortcuts.all(in: Data(json.utf8), macSaved: nil)
    }

    @Test("One that ends in a shortcut of macOS takes its name")
    func known() throws {
        let found = try items("""
            {"description": "GNOME", "manipulators": [
                {"from": {"key_code": "left_arrow", "modifiers": {"mandatory": ["control", "option", "shift"]}},
                 "to": [{"key_code": "left_arrow", "modifiers": ["fn", "left_control", "left_shift"]}]},
                {"from": {"key_code": "left_arrow", "modifiers": {"mandatory": ["right_command"], "optional": ["any"]}},
                 "to": [{"key_code": "left_arrow", "modifiers": ["fn", "left_control"]}]},
                {"from": {"key_code": "page_up", "modifiers": {"mandatory": "right_command"}},
                 "to": {"key_code": "left_arrow", "modifiers": "left_control"}}
            ]}
            """)
        #expect(found == [
            item("Arrange Left and Right", [.control, .option, .shift], "←"),
            item("Tile Left Half", .rightCommand, "←"), item("Previous desktop", .rightCommand, "⇞"),
        ])
    }

    @Test("Otherwise it shows its description, or the one of its rule, or what it sends")
    func descriptions() throws {
        let found = try items("""
            {"description": "Tabs", "manipulators": [
                {"from": {"key_code": "1", "modifiers": {"mandatory": ["left_option"]}},
                 "to": [{"key_code": "1", "modifiers": ["left_command"]}]},
                {"description": "Own", "from": {"key_code": "f18"}, "to": [{"shell_command": "x"}]}
            ]},
            {"manipulators": [
                {"from": {"key_code": "a", "modifiers": {"mandatory": ["fn"]}},
                 "to": [{"key_code": "b", "modifiers": ["left_command"]}]},
                {"from": {"key_code": "b", "modifiers": {"mandatory": ["fn"]}}, "to": [{"shell_command": "x"}]}
            ]}
            """)
        #expect(found == [
            item("Tabs", .option, "1"), item("Own", [], "F18"),
            item("Sends ⌘B", .function, "A"), item("No description", .function, "B"),
        ])
    }

    @Test("What depends on a condition has no single name")
    func severalActions() throws {
        let found = try items("""
            {"description": "Desktop", "manipulators": [
                {"from": {"key_code": "1", "modifiers": {"mandatory": ["command"]}}, "to": [
                    {"key_code": "up_arrow", "modifiers": ["left_control"], "conditions": []},
                    {"key_code": "down_arrow", "modifiers": ["left_control"], "conditions": []}]}
            ]}
            """)
        #expect(found == [item("Desktop", .command, "1")])
    }

    @Test("Rules that are off, repeated keys and keys that type another are left out")
    func leftOut() throws {
        let same = """
            {"from": {"key_code": "k", "modifiers": {"mandatory": ["command"]}}, "to": [{"shell_command": "x"}]}
            """
        let found = try items("""
            {"description": "Off", "enabled": false, "manipulators": [\(same)]},
            {"description": "On", "manipulators": [\(same), \(same),
                {"from": {"key_code": "caps_lock"}, "to": [{"key_code": "escape"}]}]}
            """)
        #expect(found == [item("On", .command, "K")])
    }

    @Test("The ones of a layer say so, as their keys do nothing without it")
    func layers() throws {
        let found = try items("""
            {"description": "Apps", "manipulators": [
                {"from": {"key_code": "o"}, "to": [{"shell_command": "x"}],
                 "conditions": [{"type": "variable_if", "name": "hyper", "value": 1}, {"type": "device_if"}]},
                {"from": {"key_code": "f13"}, "to": [{"shell_command": "x"}],
                 "conditions": [{"type": "variable_if", "name": "hyper", "value": 0}]}
            ]}
            """)
        #expect(found.map(\.name) == ["Apps (while hyper is on)", "Apps"])
        #expect(found.map(\.title) == ["O", "F13"])
    }

    @Test("Caps Lock can be held like a modifier")
    func capsLock() throws {
        let found = try items("""
            {"description": "Arrows", "manipulators": [
                {"from": {"key_code": "h", "modifiers": {"mandatory": ["caps_lock"]}},
                 "to": [{"key_code": "left_arrow"}]}
            ]}
            """)
        #expect(found == [item("Arrows", .capsLock, "H")])
    }

    @Test("Keys pressed at once and buttons of the mouse")
    func otherKeys() throws {
        let found = try items("""
            {"description": "Rule", "manipulators": [
                {"from": {"simultaneous": [{"key_code": "j"}, {"key_code": "k"}]}, "to": [{"shell_command": "x"}]},
                {"from": {"pointing_button": "button4"}, "to": [{"shell_command": "x"}]},
                {"from": {"any": "key_code"}, "to": [{"shell_command": "x"}]}
            ]}
            """)
        #expect(found.map(\.title) == ["J + K", "Button4"])
    }

    @Test("A configuration that cannot be read says so", arguments: ["", "{", "[]", "{\"profiles\": 3}"])
    func broken(text: String) {
        #expect(throws: KarabinerShortcuts.Problem.unreadable) {
            try KarabinerShortcuts.all(in: Data(text.utf8), macSaved: nil)
        }
    }

    @Test("A profile without rules has no shortcuts", arguments: ["{\"profiles\": []}", "{\"profiles\": [{}]}"])
    func empty(text: String) throws {
        #expect(try KarabinerShortcuts.all(in: Data(text.utf8), macSaved: nil).isEmpty)
    }
}

@Suite("List of shortcuts")
struct ShortcutItemTests {
    @Test("Runs are one line, with or without the number in the name")
    func runs() {
        let desktops = (1...3).map { item("Switch to Desktop \($0)", .control, String($0)) }
        let tabs = (1...5).map { item("Tabs", .command, String($0)) }
        let joined = ShortcutItem.joiningRuns(desktops + tabs + [item("Other", .command, "6")])
        #expect(joined.map(\.name) == ["Switch to Desktop 1–3", "Tabs", "Other"])
        #expect(joined.map(\.title) == ["⌃1 – ⌃3", "⌘1 – ⌘5", "⌘6"])
    }

    @Test("Runs in a layer keep saying so")
    func runsInALayer() {
        let items = (1...3).map {
            ShortcutItem(name: "Desktop \($0)", keys: KeyCombination([], String($0)), note: "(while hyper is on)")
        }
        let outside = item("Desktop 4", [], "4")
        #expect(ShortcutItem.joiningRuns(items + [outside]).map(\.name) == [
            "Desktop 1–3 (while hyper is on)", "Desktop 4",
        ])
    }

    @Test("It is found by what the list shows", arguments: [
        KeyCombination(.rightCommand, "1"), KeyCombination([], "J + K"), KeyCombination(.control, "Keypad 1"),
        KeyCombination([.function, .control], "←"), KeyCombination([.command, .rightCommand], "["),
        KeyCombination(.capsLock, "O"),
    ])
    func shown(keys: KeyCombination) {
        #expect(ShortcutItem(name: "Any", keys: keys).matches(keys.title))
    }

    @Test("Each key of the ones pressed at once can be written as a word", arguments: ["caps", "left", "arrow"])
    func wordsOfSeveralKeys(search: String) {
        #expect(item("Any", [], "⇪ + ←").matches(search))
    }

    @Test("One side is told from the other")
    func sides() {
        #expect(item("Any", .rightCommand, "1").matches("right cmd"))
        #expect(!item("Any", .command, "1").matches("right cmd"))
    }

    @Test("Two runs that take turns are two lines")
    func alternateRuns() {
        let items = (1...3).flatMap {
            [item("Tabs", .command, String($0)), item("Tabs", .rightCommand, String($0))]
        }
        #expect(ShortcutItem.joiningRuns(items).map(\.title) == ["⌘1 – ⌘3", "right ⌘ 1 – right ⌘ 3"])
    }

    @Test("Symbols are found in any order, and only with their key", arguments: [
        ("⌘⇧4", true), ("⇧⌘4", true), ("⌘⇧", true), ("4⌘", true), ("⌘5", false), ("⌥4", false), ("⌘s", false),
    ])
    func symbols(search: String, isFound: Bool) {
        #expect(item("Save picture", [.shift, .command], "4").matches(search) == isFound)
    }

    @Test("Only keys that follow one another, with the same modifiers, make a run")
    func notRuns() {
        let items = [
            item("Tabs", .command, "1"), item("Tabs", .command, "3"), item("Tabs", .option, "4"),
            item("Tabs", .option, "K"),
        ]
        #expect(ShortcutItem.joiningRuns(items) == items)
    }

    @Test("It is found by its name or by its keys", arguments: [
        "", "tile", "LEFT half", "⌃", "fn", "ctrl left", "control + ←", "fn⌃←", "h", "arrow",
    ])
    func found(search: String) {
        #expect(item("Tile Left Half", [.function, .control], "←").matches(search))
    }

    @Test("And not by other things", arguments: ["right", "cmd", "⌘", "tile x", "e"])
    func notFound(search: String) {
        #expect(!item("Tile Left Half", [.function, .control], "←").matches(search))
    }

    @Test("Accents do not matter, and any key of a run finds it")
    func accentsAndRuns() {
        #expect(item("Sesión", .command, "K").matches("sesion"))
        let run = ShortcutItem.joiningRuns((1...5).map { item("Tabs", .command, String($0)) })
        #expect(run[0].matches("cmd 3"))
        #expect(run[0].matches("⌘3"))
        #expect(run[0].matches(run[0].title))
        #expect(!run[0].matches("cmd 7"))
    }
}
