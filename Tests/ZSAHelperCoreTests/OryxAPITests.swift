import Foundation
import Testing
@testable import ZSAHelperCore

@Suite("Oryx API")
struct OryxAPITests {
    @Test func asksForTheRevisionOfAVoyagerLayout() throws {
        let request = try OryxAPI.request(for: revision("nlzDl9"))
        #expect(request.url?.absoluteString == "https://oryx.zsa.io/graphql")
        #expect(request.httpMethod == "POST")
        let data = try #require(request.httpBody)
        let body = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(body["variables"] as? [String: String]
            == ["hashId": "aOa9o", "revisionId": "nlzDl9", "geometry": "voyager"])
        let query = try #require(body["query"] as? String)
        #expect(query.contains("layers { title position color keys }"))
        #expect(query.contains("navigators"))
        #expect(query.contains("combos { keyIndices layerIdx trigger }"))
    }

    @Test func acceptsALayout() throws {
        try OryxAPI.validate(Fixture.oryx.data, status: 200)
    }

    @Test func reportsWhatWentWrong() {
        func failure(_ body: String, status: Int = 200) -> String? {
            do {
                try OryxAPI.validate(Data(body.utf8), status: status)
                return nil
            } catch {
                return (error as? OryxAPI.Failure)?.message
            }
        }
        #expect(failure("{}", status: 503) == "Oryx responded with HTTP 503")
        #expect(failure(#"{"errors":[{"message":"boom"}]}"#) == "Oryx error: boom")
        #expect(failure(#"{"data":{"layout":null}}"#) == "Oryx has no such layout revision")
        #expect(failure("<html>") == "Oryx returned invalid JSON")
    }
}
