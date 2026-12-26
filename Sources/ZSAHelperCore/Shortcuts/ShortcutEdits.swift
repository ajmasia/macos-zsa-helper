import Foundation

/// A shortcut the user has written down. The app only shows it.
public struct OwnShortcut: Identifiable, Hashable, Codable, Sendable {
    public let id: UUID
    public var name: String
    /// As it was written: `cmd shift k` or `⇧⌘K`.
    public var keys: String
    public var group: String

    public init(id: UUID = UUID(), name: String = "", keys: String = "", group: String = "") {
        self.id = id
        self.name = name
        self.keys = keys
        self.group = group
    }

    public var isComplete: Bool { !name.trimmed.isEmpty && !keys.trimmed.isEmpty }

    /// What is not a combination stays as it is, such as the two steps of a shortcut of tmux.
    var item: ShortcutItem {
        let written = keys.trimmed
        return ShortcutItem(name: name.trimmed, keys: KeyCombination(written: written) ?? KeyCombination([], written))
    }
}

/// A line of the list, after what the user has changed.
public struct ShortcutRow: Identifiable, Hashable, Sendable {
    public let id: String
    public let item: ShortcutItem
    /// The name it was found with. Nil for the ones of the user.
    public let foundName: String?
    public let isHidden: Bool
    public let own: OwnShortcut?

    public var isRenamed: Bool { foundName.map { $0 != item.name } ?? false }
}

/// What the user has changed in the list of shortcuts.
public struct ShortcutEdits: Equatable, Sendable {
    public enum Source: String, Sendable {
        case karabiner, mac
    }

    /// By the id of the line.
    private var names: [String: String] = [:]
    private var hidden: Set<String> = []
    public private(set) var own: [OwnShortcut] = []

    public init() {}

    // MARK: Detected

    /// The id comes from the keys, and not from the name, which changes with the description of its rule. Only lines
    /// with the same keys need both: by their place, what was changed in one could end up in another.
    public func rows(for items: [ShortcutItem], from source: Source) -> [ShortcutRow] {
        let times = Dictionary(items.map { ($0.identity, 1) }, uniquingKeysWith: +)
        return items.map { item in
            var id = "\(source.rawValue) \(item.identity)"
            if times[item.identity] != 1 { id += " \(item.name)" }
            return ShortcutRow(id: id, item: names[id].map(item.renamed) ?? item, foundName: item.name,
                               isHidden: hidden.contains(id), own: nil)
        }
    }

    /// An empty name brings back the one it was found with.
    public mutating func rename(_ row: ShortcutRow, to name: String) {
        let name = name.trimmed
        names[row.id] = name.isEmpty || name == row.foundName ? nil : name
    }

    public mutating func setHidden(_ isHidden: Bool, _ row: ShortcutRow) {
        if isHidden { hidden.insert(row.id) } else { hidden.remove(row.id) }
    }

    // MARK: Own

    /// By group, in alphabetical order. The ones without a group go first.
    public var ownRows: [(group: String, rows: [ShortcutRow])] {
        Dictionary(grouping: own) { $0.group.trimmed }
            .sorted { $0.key.localizedStandardCompare($1.key) == .orderedAscending }
            .map { group, shortcuts in
                (group, shortcuts.map {
                    ShortcutRow(id: $0.id.uuidString, item: $0.item, foundName: nil, isHidden: false, own: $0)
                })
            }
    }

    /// Adds it, or replaces the one with its id.
    public mutating func save(_ shortcut: OwnShortcut) {
        guard shortcut.isComplete else { return }
        if let place = own.firstIndex(where: { $0.id == shortcut.id }) {
            own[place] = shortcut
        } else {
            own.append(shortcut)
        }
    }

    public mutating func delete(_ shortcut: OwnShortcut) {
        own.removeAll { $0.id == shortcut.id }
    }
}

extension ShortcutEdits: Codable {
    private enum Field: String, CodingKey {
        case names, hidden, own
    }

    /// Fields that are missing or damaged stay empty, without losing the others.
    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: Field.self)
        names = (try? fields.decode([String: String].self, forKey: .names)) ?? [:]
        hidden = (try? fields.decode(Set<String>.self, forKey: .hidden)) ?? []
        own = (try? fields.decode([OwnShortcut].self, forKey: .own)) ?? []
    }
}

/// Keeps them between runs of the app.
public struct ShortcutEditsStore {
    private static let key = "shortcuts"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> ShortcutEdits {
        defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(ShortcutEdits.self, from: $0) }
            ?? ShortcutEdits()
    }

    public func save(_ edits: ShortcutEdits) {
        guard let data = try? JSONEncoder().encode(edits) else { return }
        defaults.set(data, forKey: Self.key)
    }
}

extension String {
    fileprivate var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
