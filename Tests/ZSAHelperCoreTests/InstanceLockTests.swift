import Foundation
import Testing
@testable import ZSAHelperCore

@Suite("Only one copy of the app at a time")
struct InstanceLockTests {
    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
    private var file: URL { folder.appending(path: "support/running.lock") }

    @Test("The first copy gets it, also when the folder does not exist yet")
    func first() {
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(InstanceLock(file: file).take())
    }

    @Test("A second copy does not get it while the first one is open")
    func second() {
        defer { try? FileManager.default.removeItem(at: folder) }
        let first = InstanceLock(file: file)
        #expect(first.take())
        withExtendedLifetime(first) {
            #expect(!InstanceLock(file: file).take())
        }
    }

    @Test("It is free again once the first copy closes, although the file stays")
    func released() {
        defer { try? FileManager.default.removeItem(at: folder) }
        var first: InstanceLock? = InstanceLock(file: file)
        #expect(first?.take() == true)
        first = nil
        #expect(FileManager.default.fileExists(atPath: file.path))
        #expect(InstanceLock(file: file).take())
    }

    @Test("The app opens anyway when the file cannot be made")
    func noFile() {
        #expect(InstanceLock(file: URL(filePath: "/dev/null/running.lock")).take())
    }
}
