import Foundation

/// The shortcuts of the active profile of Karabiner-Elements, from its configuration file.
public enum KarabinerShortcuts {
    public enum Problem: Error, Equatable, Sendable {
        case notFound, unreadable
    }

    /// - Parameter macSaved: as in `MacShortcuts`, whose names are taken by the ones that end in them.
    public static func all(in data: Data, macSaved: [String: Any]?) throws(Problem) -> [ShortcutItem] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? JSON,
              let profiles = root["profiles"] as? [JSON]
        else { throw .unreadable }
        let profile = profiles.first { $0["selected"] as? Bool == true } ?? profiles.first
        let rules = (profile?["complex_modifications"] as? JSON)?["rules"] as? [JSON] ?? []
        let names = Dictionary(MacShortcuts.all(saved: macSaved).flatMap { item in
            item.keys.map { ($0, item.name) }
        }) { first, _ in first }
        var seen: Set<ShortcutItem> = []
        return rules.filter { $0["enabled"] as? Bool != false }.flatMap { rule in
            (rule["manipulators"] as? [JSON] ?? []).compactMap { item(for: $0, in: rule, names: names) }
        }
        // The same keys may be there several times, for different keyboards or apps.
        .filter { seen.insert($0).inserted }
    }

    private typealias JSON = [String: Any]

    private static func item(for manipulator: JSON, in rule: JSON, names: [KeyCombination: String]) -> ShortcutItem? {
        guard let from = manipulator["from"] as? JSON, let key = key(of: from) else { return nil }
        let wanted = strings((from["modifiers"] as? JSON)?["mandatory"])
        let keys = KeyCombination(modifiers(wanted), key)
        let actions = list(manipulator["to"])
        let target = actions.count == 1 ? target(of: actions[0]) : nil
        // One key that types another is not a shortcut.
        if keys.modifiers.isEmpty, let target, target.modifiers.isEmpty { return nil }
        let name = target.flatMap { names[$0.anySide] }
            ?? text(manipulator["description"]) ?? text(rule["description"]) ?? target.map { "Sends \($0.title)" }
        return ShortcutItem(name: name ?? "No description", keys: keys, note: layers(of: manipulator))
    }

    /// A layer made with Karabiner is a variable that is on while a key is held.
    private static func layers(of manipulator: JSON) -> String {
        let names = list(manipulator["conditions"]).filter {
            $0["type"] as? String == "variable_if" && ($0["value"] as? Int) != 0
        }.compactMap { text($0["name"]) }
        return names.isEmpty ? "" : "(while \(names.joined(separator: ", ")) is on)"
    }

    private static func target(of action: JSON) -> KeyCombination? {
        key(of: action).map { KeyCombination(modifiers(strings(action["modifiers"])), $0) }
    }

    private static func key(of event: JSON) -> String? {
        if let together = event["simultaneous"] as? [JSON] {
            let keys = together.compactMap(key)
            return keys.isEmpty ? nil : keys.joined(separator: " + ")
        }
        return codes.lazy.compactMap { event[$0] as? String }.first.map(KeyNames.karabiner)
    }

    private static let codes = [
        "key_code", "consumer_key_code", "apple_vendor_top_case_key_code", "apple_vendor_keyboard_key_code",
        "pointing_button",
    ]

    private static func modifiers(_ names: [String]) -> KeyCombination.Modifiers {
        names.reduce(into: []) { result, name in
            switch name {
            case "fn": result.insert(.function)
            case "control", "left_control": result.insert(.control)
            case "option", "left_option", "left_alt": result.insert(.option)
            case "shift", "left_shift": result.insert(.shift)
            case "command", "left_command", "left_gui": result.insert(.command)
            case "right_control": result.insert(.rightControl)
            case "right_option", "right_alt": result.insert(.rightOption)
            case "right_shift": result.insert(.rightShift)
            case "right_command", "right_gui": result.insert(.rightCommand)
            default: break
            }
        }
    }

    // Karabiner takes one value where it also takes a list.
    private static func strings(_ value: Any?) -> [String] {
        value as? [String] ?? (value as? String).map { [$0] } ?? []
    }

    private static func list(_ value: Any?) -> [JSON] { value as? [JSON] ?? (value as? JSON).map { [$0] } ?? [] }
    private static func text(_ value: Any?) -> String? { (value as? String).flatMap { $0.isEmpty ? nil : $0 } }
}
