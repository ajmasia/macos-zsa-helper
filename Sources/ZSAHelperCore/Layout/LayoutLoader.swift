import Foundation

/// Where layouts come from. Each source returns nil when it does not have the revision.
public struct LayoutSources: Sendable {
    var cached: @Sendable (RevisionID) throws -> Data?
    var store: @Sendable (Data, RevisionID) throws -> Void
    var olderCached: @Sendable (RevisionID) throws -> Data?
    var download: @Sendable (RevisionID) async throws -> Data?
    var keymapp: @Sendable (RevisionID) throws -> Data?
}

extension LayoutSources {
    public init(cache: LayoutCache, keymapp: KeymappCache) {
        self.init(
            cached: { try cache.read($0) },
            store: { try cache.write($0, for: $1) },
            olderCached: { try cache.newest(otherThan: $0) },
            download: { try await OryxAPI.download($0) },
            keymapp: { try keymapp.read($0) }
        )
    }
}

public enum OryxProblem: Sendable {
    case unreachable
    /// Oryx answered, but not with the layout asked for.
    case noLayout

    init(_ error: any Error) {
        self = error is OryxAPI.Failure || error is LayoutError ? .noLayout : .unreachable
    }
}

public struct LoadedLayout: Equatable, Sendable {
    public enum Source: String, Sendable {
        case cache, oryx, keymapp
        /// The flashed revision is not available, so this is another one of the same layout.
        case olderRevision
    }

    public let layout: Layout
    public let source: Source
    /// The revision flashed on the keyboard.
    public let requested: RevisionID
    /// Why the new download that was asked for failed.
    public internal(set) var refreshProblem: OryxProblem?
    /// What failed on the way to this layout, for the log.
    var failures: [String] = []
}

public struct LayoutUnavailable: Error {
    public let id: RevisionID
    public let problem: OryxProblem
    /// Why each source failed.
    public let reasons: [String]
}

/// Finds the layout flashed on the keyboard: in the app's cache, in Oryx, in Keymapp's cache and,
/// as a last resort, an older revision, since an old layout is better than none.
public struct LayoutLoader: Sendable {
    private let sources: LayoutSources

    public init(sources: LayoutSources) {
        self.sources = sources
    }

    /// With `refresh`, Oryx goes before the cache.
    public func load(_ id: RevisionID, refresh: Bool = false) async throws -> LoadedLayout {
        var reasons: [String] = []
        /// The reasons other than not having the layout.
        var errors: [String] = []
        var problem = OryxProblem.noLayout

        func attempt(
            _ source: LoadedLayout.Source,
            _ read: () async throws -> Data?
        ) async throws -> (LoadedLayout, Data)? {
            do {
                guard let data = try await read() else {
                    reasons.append("\(source.rawValue): not found")
                    return nil
                }
                let layout = try Layout(json: data)
                guard source == .olderRevision ? layout.id.layout == id.layout : layout.id == id else {
                    throw LayoutError("got \(layout.id.layout)/\(layout.id.revision)")
                }
                return (LoadedLayout(
                    layout: layout, source: source, requested: id,
                    refreshProblem: refresh && source != .oryx ? problem : nil
                ), data)
            } catch {
                try Task.checkCancellation()
                if source == .oryx { problem = OryxProblem(error) }
                let reason = "\(source.rawValue): \(error.localizedDescription)"
                errors.append(reason)
                reasons.append(reason)
                return nil
            }
        }

        if !refresh, let (found, _) = try await attempt(.cache, { try sources.cached(id) }) {
            return found
        }
        if case (var found, let data)? = try await attempt(.oryx, { try await sources.download(id) }) {
            found.failures = errors + save(data, for: id)
            return found
        }
        if refresh, var (found, _) = try await attempt(.cache, { try sources.cached(id) }) {
            found.failures = reasons
            return found
        }
        if var (found, _) = try await attempt(.keymapp, { try sources.keymapp(id) }) {
            found.failures = reasons
            return found
        }
        if var (found, _) = try await attempt(.olderRevision, { try sources.olderCached(id) }) {
            found.failures = reasons
            return found
        }
        throw LayoutUnavailable(id: id, problem: problem, reasons: reasons)
    }

    /// Without a copy the layout still works; it is downloaded again next time.
    private func save(_ data: Data, for id: RevisionID) -> [String] {
        do {
            try sources.store(data, id)
            return []
        } catch {
            return ["saving: \(error.localizedDescription)"]
        }
    }
}
