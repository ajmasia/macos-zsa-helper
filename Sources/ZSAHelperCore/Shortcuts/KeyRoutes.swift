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
        case tap, hold, doubleTap, combo
    }

    private struct Holder: Equatable {
        let key: Int
        let modifiers: KeyCombination.Modifiers
        /// It has to be held before the ones that turn on the layer.
        let isBefore: Bool
    }

    /// A layer that is on while some keys are held, none for the base one.
    private struct Place: Equatable {
        let held: [Int]
        var presses: [String: [Press]] = [:]
        var holders: [Holder] = []
    }

    private let names: [String]
    private var places: [Place] = []

    public init(layout: Layout, base: Int) {
        names = (0..<Layout.keyCount).map { layout.keyName($0, base: base) }
        for (layer, held) in Self.layers(of: layout, base: base) {
            places.append(Self.place(on: layer, held: held, layout: layout, base: base))
        }
        // A modifier of the base layer goes on when another layer is turned on after it.
        guard let first = places.first else { return }
        for index in places.indices.dropFirst() {
            places[index].holders += first.holders.map {
                Holder(key: $0.key, modifiers: $0.modifiers, isBefore: true)
            }
        }
    }

    /// The shortest way, such as `Space + A + M`. Nil when the layout cannot send it.
    ///
    /// - Parameter anySide: whether the right modifiers are as good as the left ones, as in macOS.
    public func route(for wanted: KeyCombination, anySide: Bool) -> String? {
        // The left ones first: Karabiner may give the right ones another use.
        best(for: wanted, anySide: false) ?? (anySide ? best(for: wanted, anySide: true) : nil)
    }

    private func best(for wanted: KeyCombination, anySide: Bool) -> String? {
        var best: (cost: Double, text: String)?
        for place in places {
            for press in place.presses[wanted.key] ?? [] where place.held.allSatisfy({ !press.keys.contains($0) }) {
                let sent = anySide ? press.sends.modifiers.anySide : press.sends.modifiers
                guard sent.isSubset(of: wanted.modifiers) else { continue }
                let holders = place.holders.filter { !press.keys.contains($0.key) && !place.held.contains($0.key) }
                guard let chosen = Self.fewest(
                    of: holders, for: wanted.modifiers.subtracting(sent), anySide: anySide, press: press
                ) else { continue }
                let cost = Self.cost(of: chosen, press: press) + Double(place.held.count)
                if cost < best?.cost ?? .infinity {
                    best = (cost, text(holding: chosen, and: place.held, press: press))
                }
            }
        }
        return best?.text
    }

    /// The keys that hold exactly these modifiers. Nil when there are none.
    private static func fewest(
        of holders: [Holder], for wanted: KeyCombination.Modifiers, anySide: Bool, press: Press
    ) -> [Holder]? {
        guard !wanted.isEmpty else { return [] }
        var best: [Holder]?
        for holder in holders {
            let modifiers = anySide ? holder.modifiers.anySide : holder.modifiers
            // Each one starts with the first that is missing, so that no group is tried twice.
            guard modifiers.isSubset(of: wanted), modifiers.contains(wanted.first) else { continue }
            guard let others = fewest(
                of: holders.filter { $0.key != holder.key }, for: wanted.subtracting(modifiers), anySide: anySide,
                press: press
            ) else { continue }
            let group = [holder] + others
            if cost(of: group, press: press) < best.map({ cost(of: $0, press: press) }) ?? .infinity { best = group }
        }
        return best
    }

    /// The number of keys. With as many, a combo goes first, as it was made for that. Then it is easier to tap, and
    /// to hold a modifier with the other hand.
    private static func cost(of holders: [Holder], press: Press) -> Double {
        let isLeft = press.keys[0] < Layout.keyCount / 2
        let sameHand = holders.count { ($0.key < Layout.keyCount / 2) == isLeft }
        let before = holders.count(where: \.isBefore)
        let how = switch press.how {
        // With something else held, it is no longer what it was made for.
        case .combo: holders.isEmpty ? -0.2 : 0.5
        case .tap: 0.0
        case .hold, .doubleTap: 0.5
        }
        return Double(press.keys.count + holders.count) + how
            + Double(sameHand) * 0.01 + Double(before) * 0.1
    }

    private func text(holding holders: [Holder], and held: [Int], press: Press) -> String {
        let inOrder = holders.sorted { $0.key < $1.key }
        let keys = inOrder.filter(\.isBefore).map(\.key) + held + inOrder.filter { !$0.isBefore }.map(\.key)
        let last = press.keys.map { names[$0] }
        let end = switch press.how {
        case .tap: last[0]
        case .hold: "hold \(last[0])"
        case .doubleTap: "\(last[0]) twice"
        case .combo: "\(last.joined(separator: " and ")) at once"
        }
        return (keys.map { names[$0] } + [end]).joined(separator: " + ")
    }

    // MARK: Reading the layout

    /// The layers that can be on while keys are held, with the fewest keys. The ones that stay on by themselves
    /// change what the whole keyboard does, so they are not a way of pressing a shortcut.
    private static func layers(of layout: Layout, base: Int) -> [(layer: Int, held: [Int])] {
        var found = [(layer: base, held: [Int]())]
        var next = 0
        while next < found.count {
            let (layer, held) = found[next]
            next += 1
            guard held.count < 2 else { continue }
            for index in 0..<Layout.keyCount where !held.contains(index) {
                let key = layout.effectiveKey(index, onLayer: layer, base: base)?.key
                for action in [key?.hold, key?.tap] {
                    guard let action, ["MO", "LT", "TT"].contains(action.code), let target = action.layer,
                          layout.layer(target) != nil, !found.contains(where: { $0.layer == target })
                    else { continue }
                    found.append((target, held + [index]))
                }
            }
        }
        return found
    }

    private static func place(on layer: Int, held: [Int], layout: Layout, base: Int) -> Place {
        var place = Place(held: held)
        func add(_ action: Layout.Action?, keys: [Int], how: How) {
            guard let sends = action?.combination else { return }
            place.presses[sends.key, default: []].append(Press(keys: keys, how: how, sends: sends))
        }
        for index in 0..<Layout.keyCount where !held.contains(index) {
            guard let key = layout.effectiveKey(index, onLayer: layer, base: base)?.key else { continue }
            add(key.tap, keys: [index], how: .tap)
            add(key.hold, keys: [index], how: .hold)
            add(key.doubleTap, keys: [index], how: .doubleTap)
            // Held, it is what it does when held.
            if let modifiers = (key.hold ?? key.tap)?.heldModifiers {
                place.holders.append(Holder(key: index, modifiers: modifiers, isBefore: false))
            }
        }
        for combo in layout.combos ?? [] where combo.layer == layer { add(combo.action, keys: combo.keys, how: .combo) }
        return place
    }
}

extension KeyCombination.Modifiers {
    /// Only one of them.
    fileprivate var first: Self { Self(rawValue: rawValue & -rawValue) }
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
        // The shortcuts tell the keypad from the numbers.
        guard code.wholeMatch(of: /KC_(KP_.*|P\d|PMNS|PEQL|PDOT|PSLS|PAST|PPLS|PENT)/) == nil,
              let label = KeycodeLabels.keys[code]
        else { return nil }
        let modifiers = sentModifiers
        if let key = Self.shifted[label] { return KeyCombination(modifiers.union(.shift), key) }
        return KeyCombination(modifiers, Self.shortcutNames[label] ?? label)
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
        default: nil
        }
        return own.map { $0.union(sentModifiers) }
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
    ]

    /// The key of each symbol that is typed with Shift.
    private static let shifted = [
        "~": "`", "!": "1", "@": "2", "#": "3", "$": "4", "%": "5", "^": "6", "&": "7", "*": "8", "(": "9", ")": "0",
        "_": "-", "+": "=", "{": "[", "}": "]", "|": "\\", ":": ";", "\"": "'", "<": ",", ">": ".", "?": "/",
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
