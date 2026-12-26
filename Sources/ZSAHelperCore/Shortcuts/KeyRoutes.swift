/// Which keys of the keyboard to press for a combination, with the layout flashed on it.
public struct KeyRoutes: Equatable, Sendable {
    /// A way of sending a key.
    private struct Press: Equatable {
        /// More than one for a combo.
        let keys: [Int]
        let how: How
        let sends: KeyCombination
    }

    private enum How {
        case tap, hold, doubleTap, tapHold, combo
    }

    private struct Holder: Equatable {
        let key: Int
        let modifiers: KeyCombination.Modifiers
        /// How many of the keys that turn on the layer are held before this one.
        let after: Int
    }

    /// A layer that is on while some keys are held, none for the base one.
    private struct Place: Equatable {
        let held: [Int]
        var presses: [String: [Press]] = [:]
        var holders: [Holder] = []

        func presses(for key: String) -> [Press] {
            presses[key] ?? together(key).map { [$0] } ?? []
        }

        /// The keys of `J + K`, which Karabiner takes at once.
        private func together(_ key: String) -> Press? {
            let parts = key.split(separator: " + ").map(String.init)
            let keys = parts.compactMap { part in
                presses[part]?.first { $0.how == .tap && $0.sends.modifiers.isEmpty }?.keys[0]
            }
            guard parts.count > 1, Set(keys).count == parts.count else { return nil }
            return Press(keys: keys, how: .combo, sends: KeyCombination([], key))
        }
    }

    private let names: [String]
    private var places: [Place] = []

    public init(layout: Layout, base: Int) {
        names = (0..<Layout.keyCount).map { layout.keyName($0, base: base) }
        for (active, held) in Self.layers(of: layout, base: base) {
            places.append(Self.place(on: active, held: held, layout: layout))
        }
        // A modifier goes on when another layer is turned on after it.
        let own = places
        for index in places.indices {
            let held = places[index].held
            for count in held.indices {
                places[index].holders += own.first { $0.held == Array(held.prefix(count)) }?.holders ?? []
            }
        }
    }

    /// The shortest way, such as `Space + A + M`. Nil when the layout cannot send it.
    ///
    /// - Parameter anySide: whether the right modifiers are as good as the left ones, as in macOS.
    public func route(for wanted: KeyCombination, anySide: Bool) -> String? {
        let wanted = wanted.withoutShiftedSymbol
        // The left ones first: Karabiner may give the right ones another use.
        return best(for: wanted, anySide: false) ?? (anySide ? best(for: wanted, anySide: true) : nil)
    }

    private func best(for wanted: KeyCombination, anySide: Bool) -> String? {
        var best: (cost: Double, text: String)?
        let keys = [wanted.key] + (anySide ? Self.sameInMac[wanted.key].map { [$0] } ?? [] : [])
        for place in places {
            for press in keys.flatMap(place.presses) where place.held.allSatisfy({ !press.keys.contains($0) }) {
                let sent = anySide ? press.sends.modifiers.serving(wanted.modifiers) : press.sends.modifiers
                guard sent.isSubset(of: wanted.modifiers) else { continue }
                let holders = place.holders.filter { !press.keys.contains($0.key) && !place.held.contains($0.key) }
                guard let chosen = Self.fewest(
                    of: holders, for: wanted.modifiers, missing: wanted.modifiers.subtracting(sent),
                    anySide: anySide, cost: { Self.cost(of: $0, press: press, layerKeys: place.held.count) }
                ) else { continue }
                let cost = Self.cost(of: chosen, press: press, layerKeys: place.held.count)
                if cost < best?.cost ?? .infinity {
                    best = (cost, text(holding: chosen, and: place.held, press: press))
                }
            }
        }
        return best?.text
    }

    /// macOS takes these keys of a PC keyboard as the function ones.
    private static let sameInMac = ["F13": "PrtSc", "F14": "ScrLk", "F15": "Pause"]

    /// The keys that hold the missing modifiers and no other than the wanted ones. Nil when there are none.
    private static func fewest(
        of holders: [Holder], for wanted: KeyCombination.Modifiers, missing: KeyCombination.Modifiers,
        anySide: Bool, cost: ([Holder]) -> Double
    ) -> [Holder]? {
        guard !missing.isEmpty else { return [] }
        var best: [Holder]?
        for holder in holders {
            let modifiers = anySide ? holder.modifiers.serving(wanted) : holder.modifiers
            // Each one starts with the first that is missing, so that no group is tried twice.
            guard modifiers.isSubset(of: wanted), modifiers.contains(missing.first) else { continue }
            guard let others = fewest(
                of: holders.filter { $0.key != holder.key }, for: wanted, missing: missing.subtracting(modifiers),
                anySide: anySide, cost: cost
            ) else { continue }
            let group = [holder] + others
            if cost(group) < best.map(cost) ?? .infinity { best = group }
        }
        return best
    }

    /// The number of keys. With as many, a combo goes first, as it was made for that. Then it is easier to tap, and
    /// to hold a modifier with the other hand.
    private static func cost(of holders: [Holder], press: Press, layerKeys: Int) -> Double {
        let isLeft = press.keys[0] < Layout.keyCount / 2
        let sameHand = holders.count { ($0.key < Layout.keyCount / 2) == isLeft }
        let before = holders.count { $0.after < layerKeys }
        let how = switch press.how {
        // With something else held, it is no longer what it was made for.
        case .combo: holders.isEmpty ? -0.2 : 0.5
        case .tap: 0.0
        case .hold, .doubleTap, .tapHold: 0.5
        }
        return Double(press.keys.count + holders.count + layerKeys) + how
            + Double(sameHand) * 0.01 + Double(before) * 0.1
    }

    private func text(holding holders: [Holder], and held: [Int], press: Press) -> String {
        let inOrder = holders.sorted { $0.key < $1.key }
        let keys = (0...held.count).flatMap { count in
            inOrder.filter { $0.after == count }.map(\.key) + held.dropFirst(count).prefix(1)
        }
        let last = press.keys.map { names[$0] }
        let end = switch press.how {
        case .tap: last[0]
        case .hold: "hold \(last[0])"
        case .doubleTap: "\(last[0]) twice"
        case .tapHold: "\(last[0]) twice, holding it"
        case .combo: "\(last.joined(separator: " and ")) at once"
        }
        return (keys.map { names[$0] } + [end]).joined(separator: " + ")
    }

    // MARK: Reading the layout

    /// The layers that can be on while keys are held, with every way of turning them on that takes the fewest. The
    /// ones that stay on by themselves change what the whole keyboard does, so they are not a way of pressing a
    /// shortcut.
    private static func layers(of layout: Layout, base: Int) -> [(active: Set<Int>, held: [Int])] {
        var found = [(active: Set([base, layout.layers.first?.index ?? base]), held: [Int]())]
        var next = 0
        while next < found.count {
            let (active, held) = found[next]
            next += 1
            guard held.count < 2 else { continue }
            for index in 0..<Layout.keyCount where !held.contains(index) {
                let key = layout.key(index, onLayers: active)
                for action in [key?.hold, key?.tap] {
                    guard let action, ["MO", "LT", "TT"].contains(action.code), let target = action.layer,
                          layout.layer(target) != nil, !active.contains(target)
                    else { continue }
                    let turnedOn = active.union([target])
                    guard !found.contains(where: { $0.active == turnedOn && $0.held.count <= held.count })
                    else { continue }
                    found.append((turnedOn, held + [index]))
                }
            }
        }
        return found
    }

    private static func place(on active: Set<Int>, held: [Int], layout: Layout) -> Place {
        var place = Place(held: held)
        func add(_ action: Layout.Action?, keys: [Int], how: How) {
            guard let sends = action?.combination ?? action?.modifierAlone else { return }
            place.presses[sends.key, default: []].append(Press(keys: keys, how: how, sends: sends))
        }
        for index in 0..<Layout.keyCount where !held.contains(index) {
            guard let key = layout.key(index, onLayers: active) else { continue }
            add(key.tap, keys: [index], how: .tap)
            add(key.hold, keys: [index], how: .hold)
            add(key.doubleTap, keys: [index], how: .doubleTap)
            add(key.tapHold, keys: [index], how: .tapHold)
            // Held, it is what it does when held.
            if let modifiers = (key.hold ?? key.tap)?.heldModifiers {
                place.holders.append(Holder(key: index, modifiers: modifiers, after: held.count))
            }
        }
        for combo in layout.combos ?? [] where combo.layer == active.max() {
            add(combo.action, keys: combo.keys, how: .combo)
        }
        return place
    }
}

extension KeyCombination.Modifiers {
    /// Only one of them.
    fileprivate var first: Self { Self(rawValue: rawValue & -rawValue) }

    /// With the right ones as the left ones, except those that are wanted on the right.
    fileprivate func serving(_ wanted: Self) -> Self {
        intersection(wanted).union(subtracting(wanted).anySide)
    }
}

extension Layout {
    /// What is written on a key: what it types on the base layer.
    fileprivate func keyName(_ index: Int, base: Int) -> String {
        let tap = effectiveKey(index, onLayer: base, base: base)?.key.tap
        if let tap, tap.modifiers.isEmpty, let sends = tap.combination, sends.modifiers.isEmpty { return sends.key }
        let label = label(ofKey: index, onLayer: base, base: base).main
        return label.isEmpty ? VoyagerGeometry.name(ofKey: index) : label
    }
}

extension Layout.Action {
    /// The combination it sends. Nil for what is not a key, such as a layer or a modifier on its own.
    fileprivate var combination: KeyCombination? {
        // Where they are depends on the country of the keyboard.
        guard !code.contains("NONUS") else { return nil }
        let keypad = code.firstMatch(of: /^KC_(?:KP_|P(?=\d$))(.+)$/).map { String($0.output.1) }
            ?? Self.shortKeypad[code]
        if let keypad {
            let key = keypad == "ENTER" ? "⌅" : "Keypad \(Self.keypadSymbols[keypad] ?? keypad)"
            return KeyCombination(sentModifiers, key)
        }
        // As Karabiner calls them.
        if let button = code.firstMatch(of: /^(?:KC_|MS_|KC_MS_)BTN(\d)$/) {
            return KeyCombination(sentModifiers, "Button\(button.output.1)")
        }
        guard let label = KeycodeLabels.keys[code] else { return nil }
        return KeyCombination(sentModifiers, Self.shortcutNames[label] ?? label).withoutShiftedSymbol
    }

    /// A modifier as a key of its own, as Karabiner can take it.
    fileprivate var modifierAlone: KeyCombination? {
        let key: String? = switch code {
        case "KC_LEFT_CTRL", "KC_LCTL": "Left Control"
        case "KC_LEFT_SHIFT", "KC_LSFT": "Left Shift"
        case "KC_LEFT_ALT", "KC_LALT": "Left Option"
        case "KC_LEFT_GUI", "KC_LGUI": "Left Command"
        case "KC_RIGHT_CTRL", "KC_RCTL": "Right Control"
        case "KC_RIGHT_SHIFT", "KC_RSFT": "Right Shift"
        case "KC_RIGHT_ALT", "KC_RALT": "Right Option"
        case "KC_RIGHT_GUI", "KC_RGUI": "Right Command"
        default: nil
        }
        return key.map { KeyCombination(sentModifiers, $0) }
    }

    /// What it holds while it is pressed, for a key that is only a modifier.
    fileprivate var heldModifiers: KeyCombination.Modifiers? {
        let own: KeyCombination.Modifiers? = switch code {
        case "KC_LEFT_CTRL", "KC_LCTL": .control
        case "KC_LEFT_SHIFT", "KC_LSFT": .shift
        case "KC_LEFT_ALT", "KC_LALT": .option
        case "KC_LEFT_GUI", "KC_LGUI": .command
        case "KC_RIGHT_CTRL", "KC_RCTL": .rightControl
        case "KC_RIGHT_SHIFT", "KC_RSFT": .rightShift
        case "KC_RIGHT_ALT", "KC_RALT": .rightOption
        case "KC_RIGHT_GUI", "KC_RGUI": .rightCommand
        case "KC_MEH", "MEH_T": [.control, .option, .shift]
        case "KC_HYPR", "ALL_T", "HYPR_T": [.control, .option, .shift, .command]
        // For one key when it is tapped, but also a modifier like the others when it is held.
        case "OSM": oneShot
        default: nil
        }
        return own.map { $0.union(sentModifiers) }
    }

    /// From a QMK expression such as `MOD_RALT` or `MOD_LCTL | MOD_LSFT`.
    private var oneShot: KeyCombination.Modifiers? {
        let bits: [String: KeyCombination.Modifiers] = [
            "MOD_LCTL": .control, "MOD_LSFT": .shift, "MOD_LALT": .option, "MOD_LGUI": .command,
            "MOD_RCTL": .rightControl, "MOD_RSFT": .rightShift, "MOD_RALT": .rightOption, "MOD_RGUI": .rightCommand,
            "MOD_MEH": [.control, .option, .shift], "MOD_HYPR": [.control, .option, .shift, .command],
        ]
        let held = (modifier ?? "").matches(of: /MOD_[A-Z]+/).compactMap { bits[String($0.output)] }
        return held.isEmpty ? nil : KeyCombination.Modifiers(held)
    }

    private var sentModifiers: KeyCombination.Modifiers {
        var sent = KeyCombination.Modifiers()
        if modifiers.contains(.control) { sent.insert(rightModifiers.contains(.control) ? .rightControl : .control) }
        if modifiers.contains(.shift) { sent.insert(rightModifiers.contains(.shift) ? .rightShift : .shift) }
        if modifiers.contains(.command) { sent.insert(rightModifiers.contains(.command) ? .rightCommand : .command) }
        if modifiers.contains(.option) { sent.insert(.option) }
        if modifiers.contains(.rightOption) { sent.insert(.rightOption) }
        return sent
    }

    /// The overlay writes them in another way.
    private static let shortcutNames = [
        "Esc": "⎋", "␣": "Space", "Del": "⌦", "Home": "↖", "End": "↘", "PgUp": "⇞", "PgDn": "⇟", "Caps": "⇪",
        "Ins": "Insert",
    ]

    private static let shortKeypad = [
        "KC_PMNS": "MINUS", "KC_PEQL": "EQUAL", "KC_PDOT": "DOT", "KC_PSLS": "SLASH", "KC_PAST": "ASTERISK",
        "KC_PPLS": "PLUS", "KC_PENT": "ENTER",
    ]
    private static let keypadSymbols = [
        "MINUS": "-", "EQUAL": "=", "DOT": ".", "SLASH": "/", "ASTERISK": "*", "PLUS": "+",
    ]
}

extension ShortcutItem {
    /// The keys of the keyboard for this line. Nil when it cannot type them.
    public func route(with routes: KeyRoutes, anySide: Bool) -> String? {
        // In a layer of Karabiner, these keys are not enough.
        guard note.isEmpty, let first = keys.first, let start = routes.route(for: first, anySide: anySide) else {
            return nil
        }
        guard let last = keys.last, keys.count > 1 else { return start }
        return routes.route(for: last, anySide: anySide).map { "\(start) – \($0)" }
    }
}
