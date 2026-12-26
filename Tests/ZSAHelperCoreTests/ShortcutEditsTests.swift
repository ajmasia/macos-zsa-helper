import Foundation
import Testing
@testable import ZSAHelperCore

@Suite("Changes of the user in the list of shortcuts")
struct ShortcutEditsTests {
    private let tabs = ShortcutItem(name: "Tabs", keys: KeyCombination(.command, "1"))
    private let half = ShortcutItem(name: "Tile Left Half", keys: KeyCombination(.option, "←"))
    private var edits = ShortcutEdits()

    private func row(_ item: ShortcutItem) -> ShortcutRow { edits.rows(for: [item], from: .karabiner)[0] }

    @Test("Renaming one changes only that one, and it is found by its new name")
    mutating func rename() {
        edits.rename(row(tabs), to: "  Safari tabs ")
        #expect(row(tabs).item.name == "Safari tabs")
        #expect(row(tabs).isRenamed)
        #expect(row(tabs).item.matches("safari"))
        #expect(row(half).item.name == "Tile Left Half")
        #expect(edits.rows(for: [tabs], from: .mac)[0].item.name == "Tabs")
    }

    @Test("An empty name, or the one it had, brings back its own", arguments: ["", " ", "Tabs"])
    mutating func restore(name: String) {
        edits.rename(row(tabs), to: "Safari tabs")
        edits.rename(row(tabs), to: name)
        #expect(!row(tabs).isRenamed)
        #expect(row(tabs).item.name == "Tabs")
    }

    @Test("The name and hiding stay when its rule changes its description, or the run grows")
    mutating func changesInKarabiner() {
        edits.rename(row(tabs), to: "Mine")
        edits.setHidden(true, row(tabs))
        let changed = ShortcutItem.joiningRuns([
            ShortcutItem(name: "Other", keys: KeyCombination(.command, "1")),
            ShortcutItem(name: "Other", keys: KeyCombination(.command, "2")),
        ])
        #expect(row(changed[0]).item.name == "Mine")
        #expect(row(changed[0]).isHidden)
    }

    @Test("Hidden ones can be shown again")
    mutating func hide() {
        edits.setHidden(true, row(tabs))
        #expect(row(tabs).isHidden)
        edits.setHidden(false, row(tabs))
        #expect(!row(tabs).isHidden)
    }

    @Test("Two lines with the same keys are told apart, and keep their changes when the other comes or goes")
    mutating func sameKeys() {
        let other = ShortcutItem(name: "Other", keys: KeyCombination(.command, "1"))
        edits.rename(row(tabs), to: "Mine")
        edits.setHidden(true, row(tabs))
        let both = edits.rows(for: [other, tabs], from: .karabiner)
        #expect(Set(both.map(\.id)).count == 2)
        #expect(both.map(\.item.name) == ["Other", "Mine"])
        #expect(both.map(\.isHidden) == [false, true])
        edits.rename(both[0], to: "Second")
        #expect(row(tabs).item.name == "Mine")
        #expect(row(other).item.name == "Second")
    }

    @Test("Changing one after its description did leaves nothing behind")
    mutating func changedTwice() {
        edits.rename(row(tabs), to: "Mine")
        let renamed = ShortcutItem(name: "New description", keys: KeyCombination(.command, "1"))
        edits.setHidden(true, row(renamed))
        #expect(row(renamed).item.name == "Mine")
        edits.setHidden(false, row(renamed))
        edits.rename(row(renamed), to: "")
        #expect(edits == ShortcutEdits())
    }

    @Test("Text that is not a combination is found as it was written", arguments: ["ctrl+b %", "cmd+k cmd+s", "⌘K ⌘S"])
    mutating func sequences(keys: String) {
        edits.save(OwnShortcut(name: "Any", keys: keys))
        let item = edits.ownRows[0].rows[0].item
        #expect(item.title == keys)
        #expect(item.matches(keys))
    }

    @Test("Keys with an accent or a tilde are found", arguments: ["cmd ñ", "⌘Ñ", "ñ"])
    mutating func accents(search: String) {
        edits.save(OwnShortcut(name: "Any", keys: "cmd ñ"))
        #expect(edits.ownRows[0].rows[0].item.matches(search))
    }

    @Test("Own entries are added, changed and deleted, by group")
    mutating func own() {
        var launcher = OwnShortcut(name: "Launcher", keys: "alt space")
        edits.save(launcher)
        edits.save(OwnShortcut(name: "Split", keys: "ctrl b %", group: "tmux"))
        edits.save(OwnShortcut(name: "Copy", keys: "cmd c", group: "Editor"))
        #expect(edits.ownRows.map(\.group) == ["", "Editor", "tmux"])
        #expect(edits.ownRows.flatMap(\.rows).map(\.item.title) == ["⌥Space", "⌘C", "ctrl b %"])
        launcher.name = "Raycast"
        edits.save(launcher)
        #expect(edits.own.map(\.name) == ["Raycast", "Split", "Copy"])
        edits.delete(launcher)
        #expect(edits.own.map(\.name) == ["Split", "Copy"])
    }

    @Test("One without a name or keys is not saved")
    mutating func incomplete() {
        edits.save(OwnShortcut(name: " ", keys: "cmd c"))
        edits.save(OwnShortcut(name: "Copy", keys: ""))
        #expect(edits.own.isEmpty)
    }

    @Test("Everything is kept, and damage in one part does not lose the others")
    mutating func saved() throws {
        edits.rename(row(tabs), to: "Mine")
        edits.setHidden(true, row(half))
        edits.save(OwnShortcut(name: "Copy", keys: "cmd c"))
        let defaults = MemoryDefaults()
        let store = ShortcutEditsStore(defaults: defaults)
        #expect(store.load() == ShortcutEdits())
        store.save(edits)
        #expect(store.load() == edits)

        let data = try #require(defaults.data(forKey: "shortcuts"))
        var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json["found"] = 3
        defaults.set(try JSONSerialization.data(withJSONObject: json), forKey: "shortcuts")
        #expect(store.load().own == edits.own)
    }
}

@Suite("Keys written by a person")
struct WrittenKeysTests {
    @Test("Words and symbols, in any order", arguments: [
        ("cmd shift k", "⇧⌘K"), ("⌘⇧K", "⇧⌘K"), ("Ctrl+Alt+Left", "⌃⌥←"), ("alt space", "⌥Space"),
        ("right cmd 1", "right ⌘ 1"), ("cmd right", "⌘→"), ("right cmd right", "right ⌘ →"), ("f19", "F19"),
        ("cmd + +", "⌘+"), ("⌘+", "⌘+"), ("fn f", "fn F"), ("⌥/", "⌥/"), ("⌘→", "⌘→"),
    ])
    func combinations(text: String, title: String) {
        #expect(KeyCombination(written: text)?.title == title)
    }

    @Test("Anything else is not a combination", arguments: ["", "cmd", "ctrl b %", "hello", "cmd right right k", "f99"])
    func others(text: String) {
        #expect(KeyCombination(written: text) == nil)
    }

    @Test("What a combination shows reads as the same one")
    func roundTrip() {
        for item in MacShortcuts.all(saved: nil) {
            #expect(KeyCombination(written: item.title) == item.keys[0])
        }
    }
}
