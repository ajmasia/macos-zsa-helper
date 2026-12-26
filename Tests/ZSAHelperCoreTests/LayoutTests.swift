import Foundation
import Testing
@testable import ZSAHelperCore

/// Real revisions of a Voyager layout, shared with the GNOME extension.
enum Fixture: String {
    case keymapp = "keymapp-revision-aOa9o-nlzDl9"
    case oryx = "oryx-graphql-aOa9o-nlzDl9"
    case trackpad = "oryx-graphql-aOa9o-m57ozV"
    case leftTrackball = "oryx-navigator-left-trackball"

    var data: Data {
        get throws {
            let url = try #require(Bundle.module.url(
                forResource: rawValue, withExtension: "json", subdirectory: "Fixtures"
            ))
            return try Data(contentsOf: url)
        }
    }

    /// The Oryx response for the same layout, with other values in its revision.
    static func revision(_ values: [String: Any]) throws -> Data {
        var root = try #require(JSONSerialization.jsonObject(with: oryx.data) as? [String: Any])
        var data = try #require(root["data"] as? [String: Any])
        var layout = try #require(data["layout"] as? [String: Any])
        var revision = try #require(layout["revision"] as? [String: Any])
        revision.merge(values) { $1 }
        layout["revision"] = revision
        data["layout"] = layout
        root["data"] = data
        return try JSONSerialization.data(withJSONObject: root)
    }
}

func revision(_ id: String, layout: String = "aOa9o") throws -> RevisionID {
    try #require(RevisionID(layout: layout, revision: id))
}

@Suite("Layout")
struct LayoutTests {
    @Test func readsARevisionCachedByKeymapp() throws {
        let layout = try Layout(json: Fixture.keymapp.data)
        #expect(layout.id == RevisionID(layout: "aOa9o", revision: "nlzDl9"))
        #expect(layout.title == "Personal Settings")
        #expect(layout.layers.map(\.title) == ["Main", "Nav", "Sym", "Brd+Sys", "Sym+Num"])
        #expect(layout.layers.allSatisfy { $0.keys.count == 52 })
    }

    @Test func readsTheOryxResponseAsTheSameLayout() throws {
        var oryx = try Layout(json: Fixture.oryx.data)
        // Keymapp's copy does not have them.
        oryx.combos = nil
        #expect(try oryx == Layout(json: Fixture.keymapp.data))
    }

    @Test func normalisesActionsModifiersAndLabels() throws {
        let layers = try Layout(json: Fixture.oryx.data).layers
        #expect(layers[0].keys[7].tap == Layout.Action(code: "KC_Q"))
        #expect(layers[0].keys[24] == Layout.Key(
            tap: .init(code: "KC_SPACE"), hold: .init(code: "MO", layer: 1)
        ))
        #expect(layers[0].keys[12].tap == Layout.Action(code: "OSM", modifier: "MOD_RALT"))
        #expect(layers[1].keys[34] == Layout.Key(
            tap: .init(code: "KC_TAB", modifiers: [.control, .shift]), customLabel: "Prev Tab"
        ))
        #expect(layers[2].keys[0] == Layout.Key())
    }

    @Test func keepsLayerColoursAndDropsEmptyOnes() throws {
        let layers = try Layout(json: Fixture.oryx.data).layers
        #expect(layers[0].color == "#ffffff")
        #expect(layers[1].color == nil)
    }

    @Test func sortsLayersByPositionAndNamesUntitledOnes() throws {
        let keys = [Any](repeating: [String: Any](), count: 52)
        let unsorted: [[String: Any]] = [
            ["position": 1, "title": "", "keys": keys],
            ["position": 0, "title": "First", "keys": keys],
        ]
        let layers = try Layout(json: Fixture.revision(["layers": unsorted])).layers
        #expect(layers.map(\.title) == ["First", "Layer 1"])
    }

    @Test func rejectsLayoutsItCannotDraw() throws {
        #expect(throws: LayoutError.self) { try Layout(json: Data("<html>".utf8)) }
        #expect(throws: LayoutError.self) { try Layout(json: Data("{}".utf8)) }
        #expect(throws: LayoutError.self) { try Layout(json: Fixture.revision(["layers": []])) }
        #expect(throws: LayoutError.self) {
            try Layout(json: Fixture.revision(["layers": [["title": "Short", "keys": [[:]]]]]))
        }
    }

    @Test func readsNavigators() throws {
        let layout = try Layout(json: Fixture.trackpad.data)
        #expect(layout.navigators == [.init(side: .right, kind: .trackpad, autoMouseLayer: 6)])
        #expect(layout.layers[6].title == "Mouse")
        #expect(try Layout(json: Fixture.leftTrackball.data).navigators == [.init(side: .left, kind: .trackball)])
        #expect(try Layout(json: Fixture.oryx.data).navigators.isEmpty)
    }

    @Test func toleratesNavigatorsItDoesNotRecognise() throws {
        func navigators(_ value: Any) throws -> [Layout.Navigator] {
            try Layout(json: Fixture.revision(["navigators": value])).navigators
        }
        #expect(try navigators("trackpad").isEmpty)
        #expect(try navigators(["right": NSNull(), "left": "x"]).isEmpty)
        #expect(try navigators(["right": ["kind": "joystick", "automouseLayer": "6"]])
            == [.init(side: .right, kind: .unknown)])
        #expect(try navigators(["right": ["kind": "trackpad", "automouseLayer": -1]])
            == [.init(side: .right, kind: .trackpad)])
        #expect(try navigators(["right": [:], "left": ["kind": "trackpad"]]).map(\.side) == [.left, .right])
    }

    @Test(arguments: ["", "x' OR 1=1 --", "../etc", "a b", "ñ"])
    func rejectsIdsThatAreNotFromOryx(id: String) {
        #expect(RevisionID(layout: id, revision: "nlzDl9") == nil)
        #expect(RevisionID(layout: "aOa9o", revision: id) == nil)
    }
}
