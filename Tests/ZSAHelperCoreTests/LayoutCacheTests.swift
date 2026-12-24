import Foundation
import SQLite3
import Testing
@testable import ZSAHelperCore

/// A folder removed when the test ends.
final class TemporaryFolder {
    let url = FileManager.default.temporaryDirectory.appending(path: "zsa-helper-\(UUID().uuidString)")
    deinit { try? FileManager.default.removeItem(at: url) }
}

@Suite("Layout cache")
struct LayoutCacheTests {
    private let folder = TemporaryFolder()
    private var cache: LayoutCache { LayoutCache(folder: folder.url) }

    @Test func returnsWhatItStored() throws {
        #expect(try cache.read(revision("first1")) == nil)
        try cache.write(Data("one".utf8), for: revision("first1"))
        #expect(try cache.read(revision("first1")) == Data("one".utf8))
        try cache.write(Data("two".utf8), for: revision("first1"))
        #expect(try cache.read(revision("first1")) == Data("two".utf8))
    }

    @Test func findsTheNewestOtherRevisionOfALayout() throws {
        #expect(try cache.newest(otherThan: revision("current")) == nil)
        let first = try Fixture.oryx.data
        let second = try Fixture.trackpad.data
        try save(first, as: "nlzDl9", secondsAgo: 30)
        try save(second, as: "m57ozV", secondsAgo: 20)
        try cache.write(Data("other".utf8), for: revision("zzz999", layout: "other"))
        #expect(try cache.newest(otherThan: revision("current")) == second)
        #expect(try cache.newest(otherThan: revision("m57ozV")) == first)
    }

    @Test func skipsDamagedRevisions() throws {
        let damaged = Data("{".utf8)
        try save(damaged, as: "broken", secondsAgo: 10)
        // With nothing better it is returned, so that the reason can be reported.
        #expect(try cache.newest(otherThan: revision("current")) == damaged)
        let good = try Fixture.oryx.data
        try save(good, as: "nlzDl9", secondsAgo: 30)
        #expect(try cache.newest(otherThan: revision("current")) == good)
    }

    private func save(_ data: Data, as id: String, secondsAgo age: Double) throws {
        try cache.write(data, for: revision(id))
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSinceNow: -age)],
            ofItemAtPath: folder.url.appending(path: "aOa9o-\(id).json").path
        )
    }
}

@Suite("Keymapp cache")
struct KeymappCacheTests {
    private let folder = TemporaryFolder()
    private var file: URL { folder.url.appending(path: "keymapp.sqlite3") }

    @Test func readsARevision() throws {
        try FileManager.default.createDirectory(at: folder.url, withIntermediateDirectories: true)
        var database: OpaquePointer?
        try #require(sqlite3_open(file.path, &database) == SQLITE_OK)
        // The same table Keymapp creates.
        try #require(sqlite3_exec(database, """
            CREATE TABLE revision (revisionId TEXT NOT NULL UNIQUE, data BLOB DEFAULT NULL);
            INSERT INTO revision VALUES ('nlzDl9', '{"layout":1}'), ('empty1', NULL);
            """, nil, nil, nil) == SQLITE_OK)
        sqlite3_close(database)

        let keymapp = KeymappCache(file: file)
        #expect(try keymapp.read(revision("nlzDl9")) == Data(#"{"layout":1}"#.utf8))
        #expect(try keymapp.read(revision("empty1")) == nil)
        #expect(try keymapp.read(revision("other1")) == nil)
    }

    @Test func isEmptyWithoutKeymapp() throws {
        #expect(try KeymappCache(file: file).read(revision("nlzDl9")) == nil)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func failsWhenTheDatabaseIsNotWhatItExpects() throws {
        try FileManager.default.createDirectory(at: folder.url, withIntermediateDirectories: true)
        try Data("not a database".utf8).write(to: file)
        #expect(throws: LayoutError.self) { try KeymappCache(file: file).read(revision("nlzDl9")) }
    }
}
