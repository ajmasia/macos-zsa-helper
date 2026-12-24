import Foundation
import SQLite3

/// The database where Keymapp keeps the revisions it has downloaded. It is only read, and only
/// when Oryx cannot be reached.
public struct KeymappCache: Sendable {
    private let file: URL

    public init(file: URL) {
        self.file = file
    }

    /// Nil when Keymapp is not installed or never saw the revision.
    public func read(_ id: RevisionID) throws(LayoutError) -> Data? {
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        var database: OpaquePointer?
        var statement: OpaquePointer?
        defer {
            sqlite3_finalize(statement)
            sqlite3_close(database)
        }
        guard sqlite3_open_v2(file.path, &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              sqlite3_prepare_v2(
                  database, "SELECT data FROM revision WHERE revisionId = ?1", -1, &statement, nil
              ) == SQLITE_OK
        else { throw failure(database) }

        // SQLite copies the id: Swift only lends it during the call.
        let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        guard sqlite3_bind_text(statement, 1, id.revision, -1, copy) == SQLITE_OK else { throw failure(database) }

        switch sqlite3_step(statement) {
        case SQLITE_ROW:
            guard let bytes = sqlite3_column_blob(statement, 0) else { return nil }
            return Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, 0)))
        case SQLITE_DONE:
            return nil
        default:
            throw failure(database)
        }
    }

    private func failure(_ database: OpaquePointer?) -> LayoutError {
        LayoutError("Keymapp's database: \(String(cString: sqlite3_errmsg(database)))")
    }
}
