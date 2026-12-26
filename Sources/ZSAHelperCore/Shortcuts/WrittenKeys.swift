extension KeyCombination {
    /// Reads what a person writes: `cmd shift k`, `⌘⇧K`, `ctrl+alt+left`, `right cmd 1`. Nil when it is not one key
    /// with its modifiers.
    public init?(written text: String) {
        var words = Self.words(in: text)
        guard let last = words.popLast(), let key = Self.key(last) else { return nil }
        var modifiers = Modifiers()
        var isRight = false
        for word in words {
            if word == "right", !isRight {
                isRight = true
                continue
            }
            guard let modifier = Modifiers(word: word, isRight: isRight) else { return nil }
            modifiers.insert(modifier)
            isRight = false
        }
        guard !isRight else { return nil }
        self.init(modifiers, key)
    }

    private static func words(in text: String) -> [String] {
        // The key can be the one that separates: `cmd + +`.
        var text = text.lowercased()
        let endsInPlus = text.hasSuffix("+")
        if endsInPlus { text.removeLast() }
        for symbol in ["⌃", "⌥", "⇧", "⌘"] { text = text.replacing(symbol, with: " \(symbol) ") }
        return text.split { $0.isWhitespace || $0 == "+" }.map(String.init) + (endsInPlus ? ["+"] : [])
    }

    private static func key(_ word: String) -> String? {
        if let known = KeyNames.written[word] { return known }
        if word.wholeMatch(of: /f([1-9]|1\d|2[0-4])/) != nil { return word.uppercased() }
        // A modifier on its own is not a key.
        guard word.count == 1, Modifiers(word: word, isRight: false) == nil else { return nil }
        return word.uppercased()
    }
}
