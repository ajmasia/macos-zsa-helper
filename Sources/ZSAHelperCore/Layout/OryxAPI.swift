import Foundation

/// The public GraphQL API of Oryx, which needs no account to read a layout.
public enum OryxAPI {
    public struct Failure: LocalizedError, Equatable {
        public let message: String
        public var errorDescription: String? { message }
    }

    private static let query = """
        query getLayout($hashId: String!, $revisionId: String!, $geometry: String) {
          layout(hashId: $hashId, geometry: $geometry, revisionId: $revisionId) {
            hashId
            title
            revision {
              hashId
              layers { title position color keys }
              navigators
              combos { keyIndices layerIdx trigger }
            }
          }
        }
        """

    static func request(for id: RevisionID) throws -> URLRequest {
        var request = URLRequest(url: URL(string: "https://oryx.zsa.io/graphql")!, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("zsa-helper", forHTTPHeaderField: "User-Agent")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "operationName": "getLayout",
            "query": query,
            "variables": ["hashId": id.layout, "revisionId": id.revision, "geometry": "voyager"],
        ])
        return request
    }

    /// Downloads a revision, as JSON that `Layout` can read.
    public static func download(_ id: RevisionID) async throws -> Data {
        // Ephemeral: no cookies, and the app keeps its own copy.
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request(for: id))
        try validate(data, status: (response as? HTTPURLResponse)?.statusCode ?? 0)
        return data
    }

    static func validate(_ data: Data, status: Int) throws {
        guard status == 200 else { throw Failure(message: "Oryx responded with HTTP \(status)") }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw Failure(message: "Oryx returned invalid JSON")
        }
        if let errors = json["errors"] as? [[String: Any]], !errors.isEmpty {
            let messages = errors.map { $0["message"] as? String ?? "unknown" }
            throw Failure(message: "Oryx error: \(messages.joined(separator: "; "))")
        }
        guard (json["data"] as? [String: Any])?["layout"] is [String: Any] else {
            throw Failure(message: "Oryx has no such layout revision")
        }
    }
}
