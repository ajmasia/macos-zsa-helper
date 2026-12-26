import Foundation

/// A line of the list of shortcuts.
public struct ShortcutItem: Hashable, Sendable {
    public var name: String
    /// More than one when the line stands for a run, such as ⌘1 to ⌘5.
    public private(set) var keys: [KeyCombination]

    public init(name: String, keys: KeyCombination) {
        self.name = name
        self.keys = [keys]
    }

    public var title: String {
        guard let first = keys.first, let last = keys.last, keys.count > 1 else { return keys.first?.title ?? "" }
        return "\(first.title) – \(last.title)"
    }

    // MARK: Runs

    /// Joins the ones that only differ in a number that goes up, in the keys and maybe in the name.
    public static func joiningRuns(_ items: [ShortcutItem]) -> [ShortcutItem] {
        var result: [(item: ShortcutItem, stem: String)] = []
        for item in items {
            let stem = item.stem
            if let last = result.last, last.stem == stem, item.follows(last.item) {
                result[result.count - 1].item.keys += item.keys
            } else {
                result.append((item, stem))
            }
        }
        return result.map { item, stem in
            guard item.keys.count > 1, stem != item.name, let first = item.keys.first, let last = item.keys.last
            else { return item }
            var item = item
            item.name = "\(stem) \(first.key)–\(last.key)"
            return item
        }
    }

    /// The name without the number of its key: "Switch to Desktop" for ⌃2, "Switch to Desktop 2".
    private var stem: String {
        guard let key = keys.first?.key, Int(key) != nil, name.hasSuffix(" \(key)") else { return name }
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
        let name = Self.plain(name)
        let nameWords = name.split { !$0.isLetter && !$0.isNumber }
        let titles = keys.map { Self.plain($0.title.replacing(" ", with: "")) }
        let keyWords = Set(keys.flatMap(\.words))
        return Self.plain(search).split { $0.isWhitespace || $0 == "+" }.allSatisfy { word in
            if titles.contains(where: { $0 == word }) || keyWords.contains(String(word)) { return true }
            // A letter on its own is a key, or how a word starts: it is inside almost every name.
            if word.count == 1, word.allSatisfy({ $0.isLetter || $0.isNumber }) {
                return nameWords.contains { $0.hasPrefix(word) }
            }
            return name.contains(word) || titles.contains { $0.contains(word) }
                || keyWords.contains { $0.hasPrefix(word) }
        }
    }

    private static func plain(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
