import Foundation
import Testing
@testable import ZSAHelperCore

@Suite("Settings of the earlier identifier")
struct EarlierSettingsTests {
    private let defaults = MemoryDefaults()

    @Test("They move to the new one, and nothing stays behind")
    func moves() {
        defaults.domains["earlier"] = ["settings": Data([1, 2]), "restingLayers": Data([3])]
        defaults.takeSettings(from: "earlier")
        #expect(defaults.data(forKey: "settings") == Data([1, 2]))
        #expect(defaults.data(forKey: "restingLayers") == Data([3]))
        #expect(defaults.domains.isEmpty)
    }

    @Test("They never replace the ones the new version has saved")
    func keepsNewer() {
        defaults.domains["earlier"] = ["settings": Data([1])]
        defaults.set(Data([2]), forKey: "settings")
        defaults.takeSettings(from: "earlier")
        #expect(defaults.data(forKey: "settings") == Data([2]))
    }

    @Test("Nothing happens without earlier settings")
    func nothingToMove() {
        defaults.set(Data([2]), forKey: "settings")
        defaults.takeSettings(from: "earlier")
        #expect(defaults.data(forKey: "settings") == Data([2]))
    }
}
