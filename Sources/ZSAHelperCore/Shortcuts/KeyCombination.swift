/// Keys pressed together, as they are shown: `⌃⌥←`.
public struct KeyCombination: Hashable, Sendable {
    public struct Modifiers: OptionSet, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }

        public static let function = Modifiers(rawValue: 1 << 0)
        public static let control = Modifiers(rawValue: 1 << 1)
        public static let option = Modifiers(rawValue: 1 << 2)
        public static let shift = Modifiers(rawValue: 1 << 3)
        public static let command = Modifiers(rawValue: 1 << 4)
        /// Only for shortcuts that tell one side from the other.
        public static let rightControl = Modifiers(rawValue: 1 << 5)
        public static let rightOption = Modifiers(rawValue: 1 << 6)
        public static let rightShift = Modifiers(rawValue: 1 << 7)
        public static let rightCommand = Modifiers(rawValue: 1 << 8)

        /// Only Karabiner uses it as one.
        public static let capsLock = Modifiers(rawValue: 1 << 9)

        private struct Kind {
            let either: Modifiers
            let right: Modifiers
            let symbol: String
            let words: [String]
        }

        /// In the order of macOS menus.
        private static let all = [
            Kind(either: .function, right: [], symbol: "fn", words: ["fn", "function", "globe"]),
            Kind(either: .capsLock, right: [], symbol: "⇪", words: ["caps", "lock"]),
            Kind(either: .control, right: .rightControl, symbol: "⌃", words: ["control", "ctrl"]),
            Kind(either: .option, right: .rightOption, symbol: "⌥", words: ["option", "alt"]),
            Kind(either: .shift, right: .rightShift, symbol: "⇧", words: ["shift"]),
            Kind(either: .command, right: .rightCommand, symbol: "⌘", words: ["command", "cmd"]),
        ]

        /// - Parameter word: its symbol, or one of its names.
        init?(word: String, isRight: Bool) {
            guard let one = Self.all.first(where: { $0.symbol == word || $0.words.contains(word) }),
                  !isRight || !one.right.isEmpty
            else { return nil }
            self = isRight ? one.right : one.either
        }

        /// macOS shortcuts work with both sides.
        var anySide: Modifiers {
            Self.all.reduce(into: []) { result, one in
                if !isDisjoint(with: [one.either, one.right]) { result.insert(one.either) }
            }
        }

        var symbols: [String] {
            Self.all.flatMap { one in
                (contains(one.either) ? [one.symbol] : [])
                    + (!one.right.isEmpty && contains(one.right) ? ["right \(one.symbol)"] : [])
            }
        }

        var words: [String] {
            Self.all.filter { anySide.contains($0.either) }.flatMap(\.words)
                + (Self.all.contains { !isDisjoint(with: $0.right) } ? ["right"] : [])
        }
    }

    public var modifiers: Modifiers
    /// As it is shown: `K`, `←`, `F5`, `Space`.
    public var key: String

    public init(_ modifiers: Modifiers, _ key: String) {
        self.modifiers = modifiers
        self.key = key
    }

    public var title: String {
        let parts = modifiers.symbols + [key]
        // Together only when each part is a single symbol, or they could not be told apart.
        return parts.joined(separator: parts.dropLast().allSatisfy { $0.count == 1 } ? "" : " ")
    }

    /// With the key as it is without Shift: `⌘?` is `⇧⌘/`.
    var withoutShiftedSymbol: KeyCombination {
        guard let plain = Self.shifted[key] else { return self }
        // A right Shift is as good.
        return KeyCombination(modifiers.contains(.rightShift) ? modifiers : modifiers.union(.shift), plain)
    }

    private static let shifted = [
        "~": "`", "!": "1", "@": "2", "#": "3", "$": "4", "%": "5", "^": "6", "&": "7", "*": "8", "(": "9", ")": "0",
        "_": "-", "+": "=", "{": "[", "}": "]", "|": "\\", ":": ";", "\"": "'", "<": ",", ">": ".", "?": "/",
    ]

    var anySide: KeyCombination { KeyCombination(modifiers.anySide, key) }

    /// Whether these are its symbols, in any order, or some of them: `⌘⇧4`, `⌃⌥`, `fn⌃←`.
    func isWritten(as text: some StringProtocol) -> Bool {
        var rest = String(text)
        for part in modifiers.anySide.symbols {
            if let place = rest.range(of: part) { rest.removeSubrange(place) }
        }
        return rest.isEmpty || keyWords.contains(rest)
    }

    /// Everything it can be searched by.
    var words: [String] {
        modifiers.words + keyWords
    }

    /// Some keys have several, such as `Keypad 1` or `J + K`.
    private var keyWords: [String] {
        // Split as a search is.
        let parts = key.split { $0.isWhitespace || $0 == "+" }.map(String.init)
        let whole = parts == [key] ? [] : KeyNames.words[key] ?? []
        return parts.flatMap { [$0.plain] + (KeyNames.words[$0] ?? []) } + whole
    }
}
