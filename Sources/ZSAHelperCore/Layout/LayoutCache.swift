import Foundation

/// Copies of the layouts already loaded, one file per revision, so they work without a network.
public struct LayoutCache: Sendable {
    private let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public func read(_ id: RevisionID) throws -> Data? {
        let file = file(for: id)
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        return try Data(contentsOf: file)
    }

    public func write(_ data: Data, for id: RevisionID) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file(for: id), options: .atomic)
    }

    /// The last saved revision of the same layout, other than this one. Damaged copies are skipped
    /// if there is a good one.
    public func newest(otherThan id: RevisionID) throws -> Data? {
        guard FileManager.default.fileExists(atPath: folder.path) else { return nil }
        let excluded = file(for: id).lastPathComponent
        let files = try FileManager.default
            .contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])
            .filter { $0.lastPathComponent.hasPrefix("\(id.layout)-") && $0.lastPathComponent != excluded }
            .sorted { try modified($0) > modified($1) }
        let readable = files.first { (try? Layout(json: Data(contentsOf: $0))) != nil }
        return try (readable ?? files.first).map { try Data(contentsOf: $0) }
    }

    private func modified(_ file: URL) throws -> Date {
        try file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate ?? .distantPast
    }

    private func file(for id: RevisionID) -> URL {
        folder.appending(path: "\(id.layout)-\(id.revision).json")
    }
}
