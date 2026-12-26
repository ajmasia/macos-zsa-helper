extension Layout {
    /// When a key takes a screenshot.
    enum ScreenshotKey: Equatable {
        case press
        /// It does something else when held.
        case tap
        case hold
    }

    /// Nil for a key that does not press the shortcut of macOS for a screenshot. Only pressing and holding it
    /// count, not a double tap.
    func screenshot(with key: Int, onLayer layer: Int, base: Int) -> ScreenshotKey? {
        guard let key = effectiveKey(key, onLayer: layer, base: base)?.key else { return nil }
        if key.tap?.takesScreenshot == true {
            let isPlain = key.hold == nil && key.doubleTap == nil && key.tapHold == nil
            return isPlain || key.hold?.takesScreenshot == true ? .press : .tap
        }
        return key.hold?.takesScreenshot == true ? .hold : nil
    }
}

extension Layout.Action {
    /// Command + Shift + 3, 4 or 5, also with Control to copy it. The symbols of those keys already have Shift.
    fileprivate var takesScreenshot: Bool {
        let needed: Layout.Modifiers
        switch code {
        case "KC_3", "KC_4", "KC_5": needed = [.command, .shift]
        case "KC_HASH", "KC_DLR", "KC_PERC": needed = .command
        default: return false
        }
        return modifiers.subtracting(.control) == needed
    }
}
