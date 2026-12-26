import Foundation
import Testing
@testable import ZSAHelperCore

@Suite("First use of the app")
struct FirstUseTests {
    private let defaults = MemoryDefaults()

    @Test("Only the first time, although nothing else is saved")
    func onlyOnce() {
        #expect(defaults.isFirstUse())
        #expect(!defaults.isFirstUse())
    }

    @Test("Not after using an earlier version", arguments: ["settings", "restingLayers"])
    func earlierVersion(key: String) {
        defaults.set(Data([1]), forKey: key)
        #expect(!defaults.isFirstUse())
    }
}
