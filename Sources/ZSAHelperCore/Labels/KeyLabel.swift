/// What a key shows on the overlay.
public struct KeyLabel: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case character, action, layer, modifier, empty }

    public var main = ""
    /// The secondary behaviour, such as the modifier or the layer of a held key.
    public var sub: String?
    public var kind = Kind.empty
    /// The key is transparent, and this is what the layers below do. Not on the base layer, which may
    /// be little more than a few changes over the first one.
    public var isInherited = false
    /// Colour the key sets on the keyboard, e.g. `#ff0000`.
    public var color: String?
    /// The key turns Caps Lock on and off.
    public var isCapsLock = false
    /// Keycodes with no known label.
    var unknownCodes: [String] = []
}

extension Layout {
    /// What a key shows on a layer.
    public func label(ofKey key: Int, onLayer layer: Int, base: Int) -> KeyLabel {
        guard let found = effectiveKey(key, onLayer: layer, base: base) else { return KeyLabel() }
        var label = label(of: found.key)
        label.isInherited = found.layer != layer && layer != base && label != KeyLabel()
        return label
    }

    /// Whether a layer for the next key stays on after this one: a modifier goes with another key, and
    /// the layer's own key turns it on again.
    func waitsForNextKey(_ key: Int, onLayer layer: Int, base: Int) -> Bool {
        guard let code = effectiveKey(key, onLayer: layer, base: base)?.key.tap?.code else { return false }
        return ["OSL", "OSM"].contains(code) || KeycodeLabels.modifiers[code] != nil
            || KeycodeLabels.modifierGroups[code] != nil
    }

    /// Whether a key clicks, as the ones of the layer that a Navigator turns on.
    public func isMouseButton(_ key: Int, onLayer layer: Int, base: Int) -> Bool {
        effectiveKey(key, onLayer: layer, base: base)?.key.tap?.code.contains("BTN") == true
    }

    /// Whether a key presses the shortcut of macOS for a screenshot: Command + Shift + 3, 4 or 5, also with
    /// Control to copy it.
    func takesScreenshot(_ key: Int, onLayer layer: Int, base: Int) -> Bool {
        guard let action = effectiveKey(key, onLayer: layer, base: base)?.key.tap else { return false }
        return ["KC_3", "KC_4", "KC_5"].contains(action.code)
            && action.modifiers.subtracting(.control) == [.command, .shift]
    }

    /// Transparent keys, and keys without any action, which Oryx compiles as transparent, do what the
    /// base layer does, and then the first one. The keyboard only reports the highest layer, so other
    /// layers in between are unknown.
    private func effectiveKey(_ index: Int, onLayer layer: Int, base: Int) -> (key: Key, layer: Int)? {
        for candidate in [layer, base, layers.first?.index ?? 0] {
            guard let keys = self.layer(candidate)?.keys, keys.indices.contains(index),
                  !keys[index].isTransparent
            else { continue }
            return (keys[index], candidate)
        }
        return nil
    }

    private func label(of key: Key) -> KeyLabel {
        let main = key.tap ?? key.hold ?? key.tapHold ?? key.doubleTap
        let primary = main.map(label(of:)) ?? KeyLabel()
        let secondary = key.tap == nil ? nil : (key.hold ?? key.tapHold).map(label(of:))

        var label = primary
        if let custom = key.customLabel {
            label.main = custom
            label.kind = custom.count <= 2 ? .character : .action
        }
        if let text = secondary?.main, !text.isEmpty, text != label.main { label.sub = text }
        label.color = key.tap?.code == "RGB" ? key.tap?.color : nil
        label.isCapsLock = main.map { ["KC_CAPS", "KC_CAPS_LOCK", "KC_CAPSLOCK"].contains($0.code) } ?? false
        label.unknownCodes += secondary?.unknownCodes ?? []
        return label
    }

    private func label(of action: Action) -> KeyLabel {
        let code = action.code
        if action.doesNothing || action.isTransparent { return KeyLabel() }
        if let prefix = KeycodeLabels.layerActions[code], let target = action.layer {
            return KeyLabel(main: prefix + (layer(target)?.title ?? "L\(target)"), kind: .layer)
        }
        if code == "OSM" { return KeyLabel(main: "1×" + action.oneShotModifiers, kind: .modifier) }
        if let text = KeycodeLabels.modifierGroups[code] { return KeyLabel(main: text, kind: .modifier) }
        if let text = KeycodeLabels.modifiers[code] {
            return KeyLabel(main: action.modifiers.symbols + text, kind: .modifier)
        }
        if let text = KeycodeLabels.actions[code] { return KeyLabel(main: text, kind: .action) }

        guard let text = KeycodeLabels.keys[code] else {
            let name = code.hasPrefix("KC_") ? String(code.dropFirst(3)) : code
            return KeyLabel(main: action.modifiers.symbols + name, kind: .action, unknownCodes: [code])
        }
        let isCharacter = action.modifiers.isEmpty && text.count == 1 && text.allSatisfy(\.isASCII)
        return KeyLabel(main: action.modifiers.symbols + text, kind: isCharacter ? .character : .action)
    }
}

extension Layout.Key {
    fileprivate var isTransparent: Bool {
        customLabel == nil && hold == nil && doubleTap == nil && tapHold == nil && tap?.isTransparent != false
    }
}

extension Layout.Action {
    fileprivate var isTransparent: Bool { ["KC_TRANSPARENT", "KC_TRNS", "_______"].contains(code) }
    fileprivate var doesNothing: Bool { ["KC_NO", "XXXXXXX"].contains(code) }

    /// From a QMK expression such as `MOD_RALT` or `MOD_LCTL | MOD_LSFT`.
    fileprivate var oneShotModifiers: String {
        let symbols = (modifier ?? "").matches(of: /MOD_[A-Z]+/)
            .map { KeycodeLabels.modifierBits[String($0.output)] ?? String($0.output.dropFirst(4)) }
        return symbols.isEmpty ? "Mod" : symbols.joined()
    }
}

extension Layout.Modifiers {
    /// In the order macOS uses in its menus.
    var symbols: String {
        var symbols = ""
        if contains(.control) { symbols += "⌃" }
        if contains(.option) || contains(.rightOption) { symbols += "⌥" }
        if contains(.shift) { symbols += "⇧" }
        if contains(.command) { symbols += "⌘" }
        return symbols
    }
}
