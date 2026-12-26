/// What QMK keycodes type or do, with a US keyboard layout on the Mac. Both the long names Oryx uses
/// (`KC_PAGE_UP`) and the short QMK aliases (`KC_PGUP`) are listed.
enum KeycodeLabels {
    static let modifiers: [String: String] = named([
        ("⇧", "LEFT_SHIFT LSFT RIGHT_SHIFT RSFT"), ("⌃", "LEFT_CTRL LCTL RIGHT_CTRL RCTL"),
        ("⌥", "LEFT_ALT LALT RIGHT_ALT RALT"), ("⌘", "LEFT_GUI LGUI RIGHT_GUI RGUI"),
    ])

    /// Keys that hold several modifiers, alone or as the hold of another key.
    static let modifierGroups: [String: String] = [
        "KC_MEH": "⌃⌥⇧", "MEH_T": "⌃⌥⇧",
        "KC_HYPR": "⌃⌥⇧⌘", "ALL_T": "⌃⌥⇧⌘", "HYPR_T": "⌃⌥⇧⌘",
    ]

    /// Bits of a one-shot modifier.
    static let modifierBits: [String: String] = [
        "MOD_LCTL": "⌃", "MOD_RCTL": "⌃", "MOD_LALT": "⌥", "MOD_RALT": "⌥",
        "MOD_LSFT": "⇧", "MOD_RSFT": "⇧", "MOD_LGUI": "⌘", "MOD_RGUI": "⌘",
        "MOD_MEH": "⌃⌥⇧", "MOD_HYPR": "⌃⌥⇧⌘",
    ]

    static let layerActions: [String: String] = [
        "MO": "▸", "LT": "▸", "TG": "⇄", "TO": "→", "TT": "⇥", "OSL": "1×", "DF": "⌂",
    ]

    static let actions: [String: String] = [
        "CW_TOGG": "CapsW", "QK_BOOT": "Flash", "QK_BOOTLOADER": "Flash",
        "TOGGLE_LAYER_COLOR": "Layer Color", "RGB": "Color", "RGB_TOG": "RGB On/Off",
        "RGB_MODE_FORWARD": "RGB ▷", "RGB_MOD": "RGB ▷", "RGB_MODE_REVERSE": "RGB ◁", "RGB_RMOD": "RGB ◁",
        "RGB_SLD": "RGB ■", "RGB_VAI": "RGB +", "RGB_VAD": "RGB −", "RGB_HUI": "Hue +", "RGB_HUD": "Hue −",
        "RGB_SAI": "Sat +", "RGB_SAD": "Sat −", "RGB_SPI": "Speed +", "RGB_SPD": "Speed −",
    ].merging(mouse) { $1 }

    static let keys: [String: String] = letters.merging(functionKeys) { $1 }.merging(named([
        ("1", "1 KP_1 P1"), ("2", "2 KP_2 P2"), ("3", "3 KP_3 P3"), ("4", "4 KP_4 P4"), ("5", "5 KP_5 P5"),
        ("6", "6 KP_6 P6"), ("7", "7 KP_7 P7"), ("8", "8 KP_8 P8"), ("9", "9 KP_9 P9"), ("0", "0 KP_0 P0"),
        // Symbols
        ("-", "MINUS MINS KP_MINUS PMNS"), ("=", "EQUAL EQL KP_EQUAL PEQL"),
        ("[", "LBRC LEFT_BRACKET"), ("]", "RBRC RIGHT_BRACKET"),
        ("\\", "BSLS BACKSLASH NONUS_BACKSLASH"), (";", "SCLN SEMICOLON"), ("'", "QUOTE QUOT"),
        ("`", "GRAVE GRV"), (",", "COMMA COMM"), (".", "DOT KP_DOT PDOT"), ("/", "SLASH SLSH KP_SLASH PSLS"),
        // Shifted symbols
        ("~", "TILD TILDE"), ("!", "EXLM EXCLAIM"), ("@", "AT"), ("#", "HASH NONUS_HASH"),
        ("$", "DLR DOLLAR"), ("%", "PERC PERCENT"), ("^", "CIRC CIRCUMFLEX"), ("&", "AMPR AMPERSAND"),
        ("*", "ASTR ASTERISK KP_ASTERISK PAST"), ("(", "LPRN LEFT_PAREN"), (")", "RPRN RIGHT_PAREN"),
        ("_", "UNDS UNDERSCORE"), ("+", "PLUS KP_PLUS PPLS"), ("{", "LCBR LEFT_CURLY_BRACE"),
        ("}", "RCBR RIGHT_CURLY_BRACE"), ("|", "PIPE"), (":", "COLN COLON"), ("\"", "DQUO DOUBLE_QUOTE DQT"),
        ("<", "LABK LEFT_ANGLE_BRACKET LT"), (">", "RABK RIGHT_ANGLE_BRACKET GT"), ("?", "QUES QUESTION"),
        // Editing
        ("↩", "ENTER ENT KP_ENTER PENT"), ("Esc", "ESCAPE ESC"), ("⌫", "BSPC BACKSPACE"), ("⇥", "TAB"),
        ("␣", "SPACE SPC"), ("Del", "DELETE DEL"), ("Ins", "INSERT INS"), ("Caps", "CAPS CAPS_LOCK CAPSLOCK"),
        ("PrtSc", "PSCR PRINT_SCREEN"), ("ScrLk", "SCRL SCROLL_LOCK"), ("Pause", "PAUS PAUSE"),
        ("Menu", "APP APPLICATION"), ("Num", "NUM_LOCK NUM NUMLOCK"),
        // Navigation
        ("←", "LEFT"), ("↓", "DOWN"), ("↑", "UP"), ("→", "RIGHT RGHT"), ("Home", "HOME"), ("End", "END"),
        ("PgUp", "PAGE_UP PGUP"), ("PgDn", "PAGE_DOWN PGDN"),
        // Media and system
        ("Mute", "AUDIO_MUTE MUTE"), ("Vol −", "AUDIO_VOL_DOWN VOLD"), ("Vol +", "AUDIO_VOL_UP VOLU"),
        ("Play", "MEDIA_PLAY_PAUSE MPLY"), ("Next", "MEDIA_NEXT_TRACK MNXT"),
        ("Prev", "MEDIA_PREV_TRACK MPRV"), ("Stop", "MEDIA_STOP MSTP"),
        ("☀+", "BRIGHTNESS_UP BRIU"), ("☀−", "BRIGHTNESS_DOWN BRID"),
        ("◁ Web", "WWW_BACK WBAK"), ("Web ▷", "WWW_FORWARD WFWD"), ("⟳", "WWW_REFRESH WREF"),
        ("Search", "WWW_SEARCH WSCH"),
    ])) { $1 }

    private static let letters = Dictionary(uniqueKeysWithValues: "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map {
        ("KC_\($0)", String($0))
    })

    private static let functionKeys = Dictionary(uniqueKeysWithValues: (1...24).map { ("KC_F\($0)", "F\($0)") })

    /// Older `KC_MS_*` and `KC_BTN*` names and the newer `MS_*` ones.
    private static let mouse: [String: String] = {
        var labels: [String: String] = [:]
        let buttons = ["Click", "Right", "Middle", "Back", "Fwd", "Button 6", "Button 7", "Button 8"]
        for (index, name) in buttons.enumerated() {
            for prefix in ["KC_MS_BTN", "KC_BTN", "MS_BTN"] { labels["\(prefix)\(index + 1)"] = name }
        }
        for (name, arrow) in [("UP", "↑"), ("DOWN", "↓"), ("LEFT", "←"), ("RIGHT", "→")] {
            for code in ["KC_MS_\(name)", "MS_\(name)"] { labels[code] = "Mouse \(arrow)" }
            for code in ["KC_MS_WH_\(name)", "MS_WH_\(name)"] { labels[code] = "Scroll \(arrow)" }
        }
        for speed in 0...2 {
            for code in ["KC_MS_ACCEL\(speed)", "MS_ACL\(speed)"] { labels[code] = "Speed \(speed)" }
        }
        return labels
    }()

    /// Each label with its keycodes, without the `KC_` prefix.
    private static func named(_ labels: [(String, String)]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: labels.flatMap { label, codes in
            codes.split(separator: " ").map { ("KC_\($0)", label) }
        })
    }
}
