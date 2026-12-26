import Foundation
import Testing
@testable import ZSAHelperCore

@Suite("Settings of the earlier identifier")
struct EarlierSettingsTests {
    private let earlier = "zsa-helper-test-\(UUID().uuidString)"
    private let current = "zsa-helper-test-\(UUID().uuidString)"

    private func withDefaults(_ body: (_ earlier: UserDefaults, _ current: UserDefaults) throws -> Void) throws {
        let old = try #require(UserDefaults(suiteName: earlier))
        let new = try #require(UserDefaults(suiteName: current))
        defer {
            old.removePersistentDomain(forName: earlier)
            new.removePersistentDomain(forName: current)
        }
        try body(old, new)
    }

    @Test("They move to the new one, and nothing stays behind")
    func moves() throws {
        try withDefaults { old, new in
            old.set(Data([1, 2]), forKey: "settings")
            old.set(Data([3]), forKey: "restingLayers")
            new.takeSettings(from: earlier)
            #expect(new.data(forKey: "settings") == Data([1, 2]))
            #expect(new.data(forKey: "restingLayers") == Data([3]))
            #expect(new.persistentDomain(forName: earlier)?.isEmpty ?? true)
        }
    }

    @Test("They never replace the ones the new version has saved")
    func keepsNewer() throws {
        try withDefaults { old, new in
            old.set("old", forKey: "settings")
            new.set("new", forKey: "settings")
            new.takeSettings(from: earlier)
            #expect(new.string(forKey: "settings") == "new")
        }
    }

    @Test("Nothing happens without earlier settings")
    func nothingToMove() throws {
        try withDefaults { _, new in
            new.set("new", forKey: "settings")
            new.takeSettings(from: earlier)
            #expect(new.string(forKey: "settings") == "new")
        }
    }
}
