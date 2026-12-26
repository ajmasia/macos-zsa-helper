/// How keys are shown, with the labels of a US keyboard.
public enum KeyNames {
    /// By virtual key code of macOS.
    static let mac: [Int: String] = [
        0: "A", 11: "B", 8: "C", 2: "D", 14: "E", 3: "F", 5: "G", 4: "H", 34: "I", 38: "J", 40: "K", 37: "L",
        46: "M", 45: "N", 31: "O", 35: "P", 12: "Q", 15: "R", 1: "S", 17: "T", 32: "U", 9: "V", 13: "W", 7: "X",
        16: "Y", 6: "Z",
        18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
        27: "-", 24: "=", 33: "[", 30: "]", 42: "\\", 41: ";", 39: "'", 50: "`", 43: ",", 47: ".", 44: "/",
        65: "Keypad .", 67: "Keypad *", 69: "Keypad +", 75: "Keypad /", 78: "Keypad -", 81: "Keypad =",
        82: "Keypad 0", 83: "Keypad 1", 84: "Keypad 2", 85: "Keypad 3", 86: "Keypad 4", 87: "Keypad 5",
        88: "Keypad 6", 89: "Keypad 7", 91: "Keypad 8", 92: "Keypad 9",
    ].merging(special) { $1 }

    /// The ones that do not type a character.
    public static let special: [Int: String] = [
        36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋", 76: "⌅", 117: "⌦",
        115: "↖", 116: "⇞", 119: "↘", 121: "⇟", 123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9",
        109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17",
        79: "F18", 80: "F19", 90: "F20",
    ]

    /// The special ones except those that every keyboard has next to the letters.
    public static let alwaysWithFunction = Set(special.keys).subtracting([36, 48, 49, 51, 53])

    /// Karabiner's name of a key.
    static func karabiner(_ code: String) -> String {
        if let known = karabinerNames[code] { return known }
        if code.count == 1 || code.wholeMatch(of: /f\d+/) != nil { return code.uppercased() }
        return code.replacing("_", with: " ").capitalized
    }

    private static let karabinerNames = [
        "return_or_enter": "↩", "escape": "⎋", "delete_or_backspace": "⌫", "delete_forward": "⌦", "tab": "⇥",
        "spacebar": "Space", "left_arrow": "←", "right_arrow": "→", "up_arrow": "↑", "down_arrow": "↓",
        "home": "↖", "end": "↘", "page_up": "⇞", "page_down": "⇟", "caps_lock": "⇪", "keypad_enter": "⌅",
        "hyphen": "-", "equal_sign": "=", "open_bracket": "[", "close_bracket": "]", "backslash": "\\",
        "non_us_pound": "Non-US #", "semicolon": ";", "quote": "'", "grave_accent_and_tilde": "`", "comma": ",",
        "period": ".", "slash": "/", "non_us_backslash": "§",
        "keypad_asterisk": "Keypad *", "keypad_plus": "Keypad +", "keypad_hyphen": "Keypad -",
        "keypad_slash": "Keypad /", "keypad_period": "Keypad .", "keypad_equal_sign": "Keypad =",
        // As the overlay calls them.
        "volume_increment": "Vol +", "volume_decrement": "Vol −", "play_or_pause": "Play",
        "fastforward": "Next", "rewind": "Prev", "scan_next_track": "Next", "scan_previous_track": "Prev",
        "display_brightness_increment": "☀+", "display_brightness_decrement": "☀−",
        "print_screen": "PrtSc", "scroll_lock": "ScrLk", "application": "Menu", "keypad_num_lock": "Num",
        "left_alt": "Left Option", "left_gui": "Left Command",
        "right_alt": "Right Option", "right_gui": "Right Command",
    ]

    /// How a person may write the ones that are not a letter.
    static let written = [
        "space": "Space", "return": "↩", "enter": "↩", "escape": "⎋", "esc": "⎋", "tab": "⇥",
        "delete": "⌫", "backspace": "⌫", "left": "←", "right": "→", "up": "↑", "down": "↓",
        "home": "↖", "end": "↘", "pageup": "⇞", "pagedown": "⇟", "insert": "Insert",
    ]

    /// Other ways of calling them in a search.
    static let words = [
        "↩": ["return", "enter"], "⎋": ["escape", "esc"], "⌫": ["delete", "backspace"], "⌦": ["delete"],
        "⇥": ["tab"], "←": ["left", "arrow"], "→": ["right", "arrow"], "↑": ["up", "arrow"], "↓": ["down", "arrow"],
        "↖": ["home"], "↘": ["end"], "⇞": ["page", "up"], "⇟": ["page", "down"], "⇪": ["caps", "lock"],
        "⌅": ["enter", "keypad"],
        "Vol +": ["volume", "up", "increment"], "Vol −": ["volume", "down", "decrement"],
        "☀+": ["brightness", "up", "increment"], "☀−": ["brightness", "down", "decrement"],
        "PrtSc": ["print", "screen"], "ScrLk": ["scroll", "lock"], "Menu": ["application"],
        "Num": ["keypad", "lock"], "Next": ["track", "forward"], "Prev": ["previous", "track", "rewind"],
        "Play": ["pause"],
        "Keypad *": ["asterisk"], "Keypad +": ["plus"], "Keypad -": ["hyphen", "minus"], "Keypad /": ["slash"],
        "Keypad .": ["period"], "Keypad =": ["equal"],
    ]
}
