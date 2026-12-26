import Foundation

/// A line of the list of shortcuts.
public struct ShortcutItem: Hashable, Sendable {
    public private(set) var name: String
    /// When it works, after the name.
    private let note: String
    /// More than one when the line stands for a run, such as ⌘1 to ⌘5.
    public private(set) var keys: [KeyCombination]

    public init(name: String, keys: KeyCombination, note: String = "") {
        self.note = note.isEmpty ? "" : " \(note)"
        self.name = name + self.note
        self.keys = [keys]
    }

    /// What tells it from the others: its first key, as a run may grow, and when it works.
    var identity: String { (keys.first?.title ?? "") + note }

    func renamed(_ name: String) -> ShortcutItem {
        var item = self
        item.name = name
        return item
    }

    public var title: String {
        guard let first = keys.first, let last = keys.last, keys.count > 1 else { return keys.first?.title ?? "" }
        return "\(first.title) – \(last.title)"
    }

    // MARK: Runs

    /// Joins the ones that only differ in a number that goes up, in the keys and maybe in the name. There may be
    /// others in between, as when a rule does each number with both sides.
    public static func joiningRuns(_ items: [ShortcutItem]) -> [ShortcutItem] {
        var result: [(item: ShortcutItem, stem: String)] = []
        for item in items {
            let stem = item.stem
            let run = result.lastIndex { last, lastStem in
                lastStem == stem && last.note == item.note && item.follows(last)
            }
            if let run {
                result[run].item.keys += item.keys
            } else {
                result.append((item, stem))
            }
        }
        return result.map { item, stem in
            guard item.keys.count > 1, stem + item.note != item.name,
                  let first = item.keys.first, let last = item.keys.last
            else { return item }
            var item = item
            item.name = "\(stem) \(first.key)–\(last.key)\(item.note)"
            return item
        }
    }

    /// The name without the note nor the number of its key: "Switch to Desktop" for ⌃2, "Switch to Desktop 2".
    private var stem: String {
        let name = name.dropLast(note.count)
        guard let key = keys.first?.key, Int(key) != nil, name.hasSuffix(" \(key)") else { return String(name) }
        return String(name.dropLast(key.count + 1))
    }

    private func follows(_ other: ShortcutItem) -> Bool {
        guard let mine = keys.first, let last = other.keys.last, mine.modifiers == last.modifiers,
              let number = Int(mine.key), let previous = Int(last.key)
        else { return false }
        return number == previous + 1
    }

    // MARK: Search

    /// Whether every word is in its name or in its keys, which can be written as symbols or as words: `⌘c`, `cmd c`.
    public func matches(_ search: String) -> Bool {
        let name = name.plain
        let nameWords = name.split { !$0.isLetter && !$0.isNumber }
        let keyWords = Set(keys.flatMap(\.words))
        return search.plain.split { $0.isWhitespace || "+–".contains($0) }.allSatisfy { word in
            if keyWords.contains(String(word)) || keys.contains(where: { $0.isWritten(as: word) }) { return true }
            // A letter on its own is a key, or how a word starts: it is inside almost every name.
            if word.count == 1, word.allSatisfy({ $0.isLetter || $0.isNumber }) {
                return nameWords.contains { $0.hasPrefix(word) }
            }
            return name.contains(word) || keyWords.contains { $0.hasPrefix(word) }
        }
    }
}

extension String {
    /// To compare without minding capitals or accents.
    var plain: String { folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
}
