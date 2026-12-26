/// The shortcuts of macOS that are switched on.
///
/// macOS saves only the ones that have been changed, so the others come from this table. Those with an id are the
/// ones that can be changed in System Settings → Keyboard → Keyboard Shortcuts.
public enum MacShortcuts {
    private struct Known {
        let id: Int?
        let name: String
        let keys: KeyCombination
        let isOn: Bool

        init(_ id: Int?, _ name: String, _ modifiers: KeyCombination.Modifiers, _ key: String, isOn: Bool = true) {
            self.id = id
            self.name = name
            keys = KeyCombination(modifiers, key)
            self.isOn = isOn
        }
    }

    /// The most useful ones.
    /// - Parameter saved: `AppleSymbolicHotKeys`, in the preferences `com.apple.symbolichotkeys`.
    public static func main(saved: [String: Any]?) -> [ShortcutItem] {
        items(useful, saved: saved)
    }

    /// The ones above and others, to know what a combination does.
    static func all(saved: [String: Any]?) -> [ShortcutItem] {
        items(useful + others, saved: saved)
    }

    private static func items(_ known: [Known], saved: [String: Any]?) -> [ShortcutItem] {
        known.compactMap { known in
            let changed = known.id.flatMap { saved?[String($0)] as? [String: Any] }
            guard (changed?["enabled"] as? Bool) ?? known.isOn else { return nil }
            return ShortcutItem(name: known.name, keys: changed.flatMap { keys(in: $0, of: known) } ?? known.keys)
        }
    }

    /// The character, the key code and the modifiers. Nil when they are the usual ones.
    private static func keys(in saved: [String: Any], of known: Known) -> KeyCombination? {
        guard let value = saved["value"] as? [String: Any], let numbers = value["parameters"] as? [Int],
              numbers.count == 3
        else { return nil }
        let none = 65535
        let typed = numbers[0] == none ? nil : UnicodeScalar(numbers[0]).map { String($0).uppercased() }
        guard let key = KeyNames.mac[numbers[1]] ?? typed else { return nil }
        var modifiers = flags.reduce(into: KeyCombination.Modifiers()) { result, flag in
            if numbers[2] & flag.bit != 0 { result.insert(flag.modifier) }
        }
        // macOS sets this one for arrows and function keys, whether or not Fn has to be held. Only the usual keys
        // tell.
        if KeyNames.alwaysWithFunction.contains(numbers[1]) {
            if KeyCombination(modifiers.union(.function), key) == known.keys { return known.keys }
            modifiers.remove(.function)
        }
        return KeyCombination(modifiers, key)
    }

    private static let flags: [(bit: Int, modifier: KeyCombination.Modifiers)] = [
        (1 << 17, .shift), (1 << 18, .control), (1 << 19, .option), (1 << 20, .command), (1 << 23, .function),
    ]

    private static let useful = apps + windows + desktops + screenshots + system

    private static let apps = [
        Known(64, "Show Spotlight search", .command, "Space"),
        Known(1, "Switch to the next app", .command, "⇥"),
        Known(27, "Next window of the app", .command, "`"),
        Known(0, "Force Quit", [.option, .command], "⎋"),
    ]

    private static let windows = [
        Known(32, "Mission Control", .control, "↑"),
        Known(33, "Application windows", .control, "↓"),
        Known(196, "Show Desktop", .function, "H"),
        Known(197, "Full Screen", .function, "F"),
        Known(237, "Fill", [.function, .control], "F"),
        Known(238, "Center", [.function, .control], "C"),
        Known(239, "Return to Previous Size", [.function, .control], "R"),
        Known(240, "Tile Left Half", [.function, .control], "←"),
        Known(241, "Tile Right Half", [.function, .control], "→"),
        Known(242, "Tile Top Half", [.function, .control], "↑"),
        Known(243, "Tile Bottom Half", [.function, .control], "↓"),
    ]

    /// The numbered ones are off until there are several desktops, and then macOS saves them.
    private static let desktops = [
        Known(79, "Previous desktop", .control, "←"),
        Known(81, "Next desktop", .control, "→"),
    ] + (1...9).map { Known(117 + $0, "Switch to Desktop \($0)", .control, String($0), isOn: false) }

    private static let screenshots = [
        Known(28, "Save picture of screen as a file", [.shift, .command], "3"),
        Known(30, "Save picture of selected area as a file", [.shift, .command], "4"),
        Known(31, "Copy picture of selected area to the clipboard", [.control, .shift, .command], "4"),
        Known(184, "Screenshot and recording options", [.shift, .command], "5"),
    ]

    private static let system = [
        Known(nil, "Lock Screen", [.control, .command], "Q"),
        Known(211, "Show Control Center", .function, "C"),
        Known(212, "Show Notification Center", .function, "N"),
        Known(50, "Emoji & Symbols", [.control, .command], "Space"),
        Known(61, "Select next source in Input menu", [.control, .option], "Space", isOn: false),
    ]

    /// Too many to list. They only give their name to the shortcuts of Karabiner that end in them.
    private static let others = [
        Known(2, "Switch to the previous app", [.shift, .command], "⇥"),
        Known(220, "Previous window of the app", [.shift, .command], "`"),
        Known(36, "Show Desktop", [], "F11"),
        Known(65, "Show Finder search window", [.option, .command], "Space"),
        Known(233, "Minimize", .command, "M"),
        Known(248, "Arrange Left and Right", [.function, .control, .shift], "←"),
        Known(249, "Arrange Right and Left", [.function, .control, .shift], "→"),
        Known(250, "Arrange Top and Bottom", [.function, .control, .shift], "↑"),
        Known(251, "Arrange Bottom and Top", [.function, .control, .shift], "↓"),
        Known(29, "Copy picture of screen to the clipboard", [.control, .shift, .command], "3"),
        Known(nil, "Log Out", [.shift, .command], "Q"),
        Known(190, "Quick Note", .function, "Q"),
        Known(52, "Turn Dock hiding on or off", [.option, .command], "D"),
        Known(60, "Select the previous input source", .control, "Space", isOn: false),
    ]
}
