import Foundation

public struct LayoutError: LocalizedError, Equatable {
    public let message: String
    public var errorDescription: String? { message }

    init(_ message: String) { self.message = message }
}

extension Layout {
    private typealias JSON = [String: Any]

    /// Reads a layout from the Oryx API (`{"data": {"layout": …}}`) or from Keymapp's cache
    /// (`{"layout": …}`). Only what the app needs is required, since the format is not documented.
    public init(json data: Data) throws(LayoutError) {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? JSON else {
            throw LayoutError("The layout is not valid JSON")
        }
        let container = root["data"] as? JSON ?? root
        guard let layout = container["layout"] as? JSON, let revision = layout["revision"] as? JSON else {
            throw LayoutError("The layout has no revision")
        }
        guard let id = RevisionID(
            layout: layout["hashId"] as? String ?? "", revision: revision["hashId"] as? String ?? ""
        ) else {
            throw LayoutError("The layout has no valid ids")
        }
        guard let layers = revision["layers"] as? [JSON], !layers.isEmpty else {
            throw LayoutError("The layout has no layers")
        }

        self.id = id
        title = Self.text(layout["title"]) ?? id.layout
        var parsed: [Layer] = []
        for (position, layer) in layers.enumerated() {
            parsed.append(try Self.layer(layer, position: position))
        }
        self.layers = parsed.sorted { $0.index < $1.index }
        navigators = Self.navigators(revision["navigators"])
        combos = revision.keys.contains("combos") ? Self.combos(revision["combos"]) : nil
    }

    private static func layer(_ json: JSON, position: Int) throws(LayoutError) -> Layer {
        let index = json["position"] as? Int ?? position
        guard let keys = json["keys"] as? [Any], keys.count == keyCount else {
            throw LayoutError("Layer \(index) does not have \(keyCount) keys")
        }
        return Layer(
            index: index,
            title: text(json["title"]) ?? "Layer \(index)",
            color: text(json["color"]),
            keys: keys.map { key($0 as? JSON ?? [:]) }
        )
    }

    private static func key(_ json: JSON) -> Key {
        Key(
            tap: action(json["tap"]),
            hold: action(json["hold"]),
            doubleTap: action(json["doubleTap"]),
            tapHold: action(json["tapHold"]),
            customLabel: text(json["customLabel"])
        )
    }

    private static func action(_ value: Any?) -> Action? {
        guard let json = value as? JSON, let code = json["code"] as? String else { return nil }
        return Action(
            code: code,
            layer: json["layer"] as? Int,
            modifiers: modifiers(json["modifiers"]),
            rightModifiers: modifiers(json["modifiers"], of: ["right"]),
            modifier: text(json["modifier"]),
            color: text(json["color"])
        )
    }

    private static func combos(_ value: Any?) -> [Combo] {
        (value as? [JSON] ?? []).compactMap { json in
            guard let keys = json["keyIndices"] as? [Int], keys.count > 1, keys.allSatisfy((0..<keyCount).contains),
                  let layer = json["layerIdx"] as? Int, let action = action((json["trigger"] as? JSON)?["tap"])
            else { return nil }
            return Combo(keys: keys, layer: layer, action: action)
        }
    }

    private static func modifiers(_ value: Any?, of sides: [String] = ["left", "right"]) -> Modifiers {
        guard let json = value as? JSON else { return [] }
        let names: [(String, Modifiers)] = [
            ("leftCtrl", .control), ("rightCtrl", .control),
            ("leftShift", .shift), ("rightShift", .shift),
            ("leftAlt", .option), ("rightAlt", .rightOption),
            ("leftGui", .command), ("rightGui", .command),
        ]
        return names.reduce(into: []) { result, item in
            if json[item.0] as? Bool == true, sides.contains(where: item.0.hasPrefix) { result.insert(item.1) }
        }
    }

    /// E.g. `{"right": {"kind": "trackpad", "automouseLayer": 6}}`.
    private static func navigators(_ value: Any?) -> [Navigator] {
        guard let json = value as? JSON else { return [] }
        return Navigator.Side.allCases.compactMap { side in
            guard let module = json[side.rawValue] as? JSON else { return nil }
            let layer = module["automouseLayer"] as? Int
            return Navigator(
                side: side,
                kind: (module["kind"] as? String).flatMap(Navigator.Kind.init) ?? .unknown,
                autoMouseLayer: layer.flatMap { $0 >= 0 ? $0 : nil }
            )
        }
    }

    private static func text(_ value: Any?) -> String? {
        guard let text = value as? String, !text.isEmpty else { return nil }
        return text
    }
}
