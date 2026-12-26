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
    /// Where it comes from and its keys.
    let place: String
    /// The name it had when it was changed, which may be another one by now.
    let editedName: String?

    public let isFromKarabiner: Bool

    public var isRenamed: Bool { foundName.map { $0 != item.name } ?? false }
}

/// What the user has changed in the list of shortcuts.
public struct ShortcutEdits: Equatable, Sendable {
    public enum Source: String, Sendable {
        case karabiner, mac
    }

    /// A change in a line that was found, with what is needed to know it again.
    private struct Edit: Hashable, Codable, Sendable {
        let place: String
        let foundName: String
        var name: String?
        var isHidden = false
    }

    private var found: [Edit] = []
    public private(set) var own: [OwnShortcut] = []

    public init() {}

    // MARK: Detected

    /// A line is known by its keys and its name. When it is the only one with its keys, they are enough, as its name
    /// changes with the description of its rule.
    public func rows(for items: [ShortcutItem], from source: Source) -> [ShortcutRow] {
        let times = Dictionary(items.map { ($0.identity, 1) }, uniquingKeysWith: +)
        return items.map { item in
            let place = "\(source.rawValue) \(item.identity)"
            let edits = found.filter { $0.place == place }
            let edit = edits.first { $0.foundName == item.name }
                ?? (times[item.identity] == 1 && edits.count == 1 ? edits[0] : nil)
            return ShortcutRow(
                id: "\(place) \(item.name)", item: edit?.name.map(item.renamed) ?? item, foundName: item.name,
                isHidden: edit?.isHidden ?? false, own: nil, place: place, editedName: edit?.foundName,
                isFromKarabiner: source == .karabiner
            )
        }
    }

    /// An empty name brings back the one it was found with.
    public mutating func rename(_ row: ShortcutRow, to name: String) {
        let name = name.trimmed
        change(row) { $0.name = name.isEmpty || name == row.foundName ? nil : name }
    }

    public mutating func setHidden(_ isHidden: Bool, _ row: ShortcutRow) {
        change(row) { $0.isHidden = isHidden }
    }

    private mutating func change(_ row: ShortcutRow, _ change: (inout Edit) -> Void) {
        guard let foundName = row.foundName else { return }
        let old = found.firstIndex { $0.place == row.place && $0.foundName == row.editedName }
            .map { found.remove(at: $0) }
        var edit = Edit(place: row.place, foundName: foundName, name: old?.name, isHidden: old?.isHidden ?? false)
        change(&edit)
        if edit.name != nil || edit.isHidden { found.append(edit) }
    }

    // MARK: Own

    /// By group, in alphabetical order. The ones without a group go first.
    public var ownRows: [(group: String, rows: [ShortcutRow])] {
        Dictionary(grouping: own) { $0.group.trimmed }
            .sorted { $0.key.localizedStandardCompare($1.key) == .orderedAscending }
            .map { group, shortcuts in
                (group, shortcuts.map {
                    ShortcutRow(id: $0.id.uuidString, item: $0.item, foundName: nil, isHidden: false, own: $0,
                                place: "", editedName: nil, isFromKarabiner: false)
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
        case found, own
    }

    /// Fields that are missing or damaged stay empty, without losing the others.
    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: Field.self)
        found = (try? fields.decode([Edit].self, forKey: .found)) ?? []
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
