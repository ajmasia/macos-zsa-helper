import Foundation
import Synchronization
import Testing
@testable import ZSAHelperCore

/// Holds a download until the test lets it go on, even if its task is cancelled.
final class Gate: Sendable {
    private struct State {
        var isOpen = false
        var arrived = false
        var held: [CheckedContinuation<Void, Never>] = []
        var watchers: [CheckedContinuation<Void, Never>] = []
    }

    private let state = Mutex(State())

    func pass() async {
        await withCheckedContinuation { continuation in
            let resumed = state.withLock { state in
                let watchers = state.watchers
                state.arrived = true
                state.watchers = []
                if state.isOpen { return watchers + [continuation] }
                state.held.append(continuation)
                return watchers
            }
            resumed.forEach { $0.resume() }
        }
    }

    func arrival() async {
        await withCheckedContinuation { continuation in
            let arrived = state.withLock { state in
                if !state.arrived { state.watchers.append(continuation) }
                return state.arrived
            }
            if arrived { continuation.resume() }
        }
    }

    func open() {
        let held = state.withLock { state in
            defer { state.held = [] }
            state.isOpen = true
            return state.held
        }
        held.forEach { $0.resume() }
    }
}

/// Layout sources held in memory; `nil` in `oryx` means that Oryx cannot be reached.
final class FakeSources: Sendable {
    struct Contents {
        var cache: [RevisionID: Data] = [:]
        var older: Data?
        var oryx: Data?
        var keymapp: Data?
        /// Oryx answers, but without the layout.
        var refuses = false
        var canWrite = true
        var downloads = 0
    }

    struct Offline: Error {}

    let contents: Mutex<Contents>
    private let gate: Gate?

    init(_ contents: Contents = Contents(), gate: Gate? = nil) {
        self.contents = Mutex(contents)
        self.gate = gate
    }

    var loader: LayoutLoader {
        LayoutLoader(sources: LayoutSources(
            cached: { id in self.contents.withLock { $0.cache[id] } },
            store: { data, id in
                try self.contents.withLock {
                    if !$0.canWrite { throw Offline() }
                    $0.cache[id] = data
                }
            },
            olderCached: { _ in self.contents.withLock { $0.older } },
            download: { _ in
                // The answer is the one of the moment of the request, however long it takes.
                let answer = self.contents.withLock {
                    $0.downloads += 1
                    return $0.oryx
                }
                if self.contents.withLock({ $0.refuses }) { throw OryxAPI.Failure(message: "HTTP 503") }
                await self.gate?.pass()
                guard let answer else { throw Offline() }
                return answer
            },
            keymapp: { _ in self.contents.withLock { $0.keymapp } }
        ))
    }
}

@Suite("Layout loader")
struct LayoutLoaderTests {
    private let flashed = RevisionID(layout: "aOa9o", revision: "nlzDl9")!

    @Test func downloadsFromOryxAndKeepsACopy() async throws {
        let sources = FakeSources(.init(oryx: try Fixture.oryx.data))
        let loaded = try await sources.loader.load(flashed)
        #expect(loaded.source == .oryx)
        #expect(loaded.layout.id == flashed)
        #expect(try sources.contents.withLock { $0.cache } == [flashed: Fixture.oryx.data])
    }

    @Test func prefersTheCacheUnlessRefreshing() async throws {
        let data = try Fixture.oryx.data
        let sources = FakeSources(.init(cache: [flashed: data], oryx: data))
        #expect(try await sources.loader.load(flashed).source == .cache)
        #expect(sources.contents.withLock { $0.downloads } == 0)
        #expect(try await sources.loader.load(flashed, refresh: true).source == .oryx)
        #expect(sources.contents.withLock { $0.downloads } == 1)
    }

    @Test func keepsTheSavedLayoutWhenRefreshingFails() async throws {
        let sources = FakeSources(.init(cache: [flashed: try Fixture.oryx.data]))
        let loaded = try await sources.loader.load(flashed, refresh: true)
        #expect(loaded.source == .cache)
        #expect(loaded.refreshProblem == .unreachable)
        #expect(sources.contents.withLock { $0.cache.count } == 1)
    }

    @Test func fallsBackToKeymapp() async throws {
        let sources = FakeSources(.init(older: try Fixture.trackpad.data, keymapp: try Fixture.keymapp.data))
        #expect(try await sources.loader.load(flashed).source == .keymapp)
    }

    @Test func showsAnOlderRevisionAsALastResort() async throws {
        let sources = FakeSources(.init(older: try Fixture.trackpad.data))
        let loaded = try await sources.loader.load(flashed)
        #expect(loaded.source == .olderRevision)
        #expect(loaded.layout.id.revision == "m57ozV")
        #expect(loaded.requested == flashed)
    }

    @Test func skipsDamagedCopies() async throws {
        let sources = FakeSources(.init(cache: [flashed: Data("{".utf8)], oryx: try Fixture.oryx.data))
        #expect(try await sources.loader.load(flashed).source == .oryx)
    }

    /// Showing the keys of another revision as if they were the flashed ones would mislead.
    @Test func rejectsAnotherRevisionThanTheOneAskedFor() async throws {
        let sources = FakeSources(.init(oryx: try Fixture.trackpad.data))
        let error = await #expect(throws: LayoutUnavailable.self) { try await sources.loader.load(flashed) }
        #expect(error?.reasons.contains("oryx: got aOa9o/m57ozV") == true)
        #expect(error?.problem == .noLayout)
        #expect(sources.contents.withLock { $0.cache.isEmpty })
    }

    @Test func worksWhenTheCopyCannotBeSaved() async throws {
        let sources = FakeSources(.init(oryx: try Fixture.oryx.data, canWrite: false))
        #expect(try await sources.loader.load(flashed).source == .oryx)
    }

    @Test func tellsAnswersWithoutTheLayoutFromNetworkProblems() async throws {
        let refused = try await #require(throws: LayoutUnavailable.self) {
            try await FakeSources(.init(refuses: true)).loader.load(flashed)
        }
        #expect(refused.problem == .noLayout)
        let offline = try await #require(throws: LayoutUnavailable.self) {
            try await FakeSources().loader.load(flashed)
        }
        #expect(offline.problem == .unreachable)
        let saved = FakeSources(.init(cache: [flashed: try Fixture.oryx.data], refuses: true))
        #expect(try await saved.loader.load(flashed, refresh: true).refreshProblem == .noLayout)
        #expect(try await saved.loader.load(flashed).refreshProblem == nil)
    }

    @Test func failsWithEveryReason() async throws {
        let error = try await #require(throws: LayoutUnavailable.self) {
            try await FakeSources().loader.load(flashed)
        }
        #expect(error.reasons.map { $0.prefix { $0 != ":" } } == ["cache", "oryx", "keymapp", "olderRevision"])
    }
}

@MainActor
@Suite("Current layout")
struct CurrentLayoutTests {
    private let flashed = RevisionID(layout: "aOa9o", revision: "nlzDl9")!
    private let firmware = KeyboardFirmware.oryx(layoutID: "aOa9o", revisionID: "nlzDl9")

    @Test func loadsTheFlashedLayoutOnce() async throws {
        let sources = FakeSources(.init(oryx: try Fixture.oryx.data))
        let current = CurrentLayout(loader: sources.loader)
        current.keyboardRuns(firmware)
        #expect(current.state == .loading(flashed))
        await current.settle()
        #expect(current.state.layout?.title == "Personal Settings")
        // Unplugged and plugged back with the same firmware.
        current.keyboardRuns(nil)
        current.keyboardRuns(firmware)
        await current.settle()
        #expect(sources.contents.withLock { $0.downloads } == 1)
    }

    @Test func followsANewRevision() async throws {
        let sources = FakeSources(.init(oryx: try Fixture.oryx.data))
        let current = CurrentLayout(loader: sources.loader)
        current.keyboardRuns(firmware)
        await current.settle()
        let newer = try Fixture.trackpad.data
        sources.contents.withLock { $0.oryx = newer }
        current.keyboardRuns(.oryx(layoutID: "aOa9o", revisionID: "m57ozV"))
        #expect(current.state.layout == nil)
        await current.settle()
        #expect(current.state.layout?.id.revision == "m57ozV")
    }

    @Test func aSlowOldRequestDoesNotReplaceANewerOne() async throws {
        let gate = Gate()
        let sources = FakeSources(.init(
            cache: [try revision("m57ozV"): try Fixture.trackpad.data], oryx: try Fixture.oryx.data
        ), gate: gate)
        let current = CurrentLayout(loader: sources.loader)
        current.keyboardRuns(firmware)
        let old = current.task
        await gate.arrival()
        current.keyboardRuns(.oryx(layoutID: "aOa9o", revisionID: "m57ozV"))
        await current.settle()
        gate.open()
        await old?.value
        #expect(current.state.layout?.id.revision == "m57ozV")
    }

    @Test(arguments: [KeyboardFirmware.other("custom"), .silent])
    func forgetsTheLayoutWhenTheFirmwareIsNotFromOryx(other: KeyboardFirmware) async throws {
        let sources = FakeSources(.init(oryx: try Fixture.oryx.data))
        let current = CurrentLayout(loader: sources.loader)
        current.keyboardRuns(firmware)
        await current.settle()
        current.keyboardRuns(other)
        #expect(current.state == .none)
        current.refresh()
        #expect(!current.isLoading)
        // Flashing the layout again brings it back.
        current.keyboardRuns(firmware)
        await current.settle()
        #expect(current.state.layout?.id == flashed)
    }

    @Test func dropsTheRequestWhenTheFirmwareIsNotFromOryx() async throws {
        let gate = Gate()
        let current = CurrentLayout(loader: FakeSources(.init(oryx: try Fixture.oryx.data), gate: gate).loader)
        current.keyboardRuns(firmware)
        let old = current.task
        await gate.arrival()
        current.keyboardRuns(.silent)
        #expect(!current.isLoading)
        gate.open()
        await old?.value
        #expect(current.state == .none)
    }

    @Test func triesAgainWhenTheNetworkReturns() async throws {
        let sources = FakeSources()
        let current = CurrentLayout(loader: sources.loader)
        current.keyboardRuns(firmware)
        await current.settle()
        #expect(current.state == .unavailable(flashed, .unreachable))
        let data = try Fixture.oryx.data
        sources.contents.withLock { $0.oryx = data }
        current.networkReturned()
        await current.settle()
        #expect(current.state.layout?.id == flashed)
        current.networkReturned()
        await current.settle()
        #expect(sources.contents.withLock { $0.downloads } == 2)
    }

    @Test func triesAgainWhenTheNetworkReturnsDuringARequest() async throws {
        let gate = Gate()
        let sources = FakeSources(gate: gate)
        let current = CurrentLayout(loader: sources.loader)
        current.keyboardRuns(firmware)
        await gate.arrival()
        let data = try Fixture.oryx.data
        sources.contents.withLock { $0.oryx = data }
        current.networkReturned()
        gate.open()
        await current.settle()
        #expect(current.state.layout?.id == flashed)
        #expect(sources.contents.withLock { $0.downloads } == 2)
    }

    @Test func replacesAnOlderRevisionWhenTheNetworkReturns() async throws {
        let sources = FakeSources(.init(older: try Fixture.trackpad.data))
        let current = CurrentLayout(loader: sources.loader)
        current.keyboardRuns(firmware)
        await current.settle()
        let data = try Fixture.oryx.data
        sources.contents.withLock { $0.oryx = data }
        current.networkReturned()
        // The older one stays visible meanwhile.
        #expect(current.state.layout?.id.revision == "m57ozV")
        await current.settle()
        #expect(current.state.layout?.id == flashed)
    }

    @Test func refreshesOnDemandKeepingTheLayoutVisible() async throws {
        let sources = FakeSources(.init(oryx: try Fixture.oryx.data))
        let current = CurrentLayout(loader: sources.loader)
        current.refresh()
        #expect(current.state == .none)
        current.keyboardRuns(firmware)
        await current.settle()
        current.refresh()
        #expect(current.state.layout?.id == flashed)
        #expect(current.isLoading)
        await current.settle()
        #expect(!current.isLoading)
        #expect(sources.contents.withLock { $0.downloads } == 2)
    }

    /// Saving can fail, and then there is no copy to go back to.
    @Test(arguments: [nil, Fixture.trackpad])
    func keepsTheVisibleLayoutWhenRefreshingFailsWithoutACopy(older: Fixture?) async throws {
        let sources = FakeSources(.init(older: try older?.data, oryx: try Fixture.oryx.data, canWrite: false))
        let current = CurrentLayout(loader: sources.loader)
        current.keyboardRuns(firmware)
        await current.settle()
        sources.contents.withLock { $0.oryx = nil }
        current.refresh()
        await current.settle()
        guard case .loaded(let loaded) = current.state else {
            Issue.record("The layout is gone")
            return
        }
        #expect(loaded.layout.id == flashed)
        #expect(loaded.refreshProblem == .unreachable)
    }

    /// Keymapp's copy may lack the Navigator data.
    @Test func keepsTheVisibleLayoutInsteadOfKeymappsCopy() async throws {
        let oryx = try Fixture.oryx.data
        let copy = try #require(String(bytes: oryx, encoding: .utf8)).replacing("Personal Settings", with: "Copy")
        let sources = FakeSources(.init(oryx: oryx, keymapp: Data(copy.utf8), canWrite: false))
        let current = CurrentLayout(loader: sources.loader)
        current.keyboardRuns(firmware)
        await current.settle()
        let visible = current.state.layout
        sources.contents.withLock { $0.oryx = nil }
        current.refresh()
        await current.settle()
        #expect(visible?.title == "Personal Settings")
        #expect(current.state.layout == visible)
        #expect(current.state.problem == .unreachable)
    }

    @Test func reportsWhyTheFlashedLayoutIsMissing() async throws {
        let sources = FakeSources(.init(older: try Fixture.trackpad.data))
        let current = CurrentLayout(loader: sources.loader)
        var failures: [[String]] = []
        current.onFailure = { failures.append($0) }
        current.keyboardRuns(firmware)
        await current.settle()
        #expect(failures.count == 1)
        #expect(failures.first?.map { $0.prefix { $0 != ":" } } == ["cache", "oryx", "keymapp"])
    }

    @Test func reportsFailedRefreshesAndCopies() async throws {
        let sources = FakeSources(.init(oryx: try Fixture.oryx.data))
        let current = CurrentLayout(loader: sources.loader)
        var failures: [[String]] = []
        current.onFailure = { failures.append($0) }
        current.keyboardRuns(firmware)
        await current.settle()
        #expect(failures.isEmpty)
        sources.contents.withLock { $0.canWrite = false }
        current.refresh()
        await current.settle()
        #expect(failures.last?.map { $0.prefix { $0 != ":" } } == ["saving"])
        sources.contents.withLock { $0.oryx = nil }
        current.refresh()
        await current.settle()
        #expect(failures.last?.map { $0.prefix { $0 != ":" } } == ["oryx"])
        #expect(failures.count == 2)
    }

    @Test func reportsADamagedCopy() async throws {
        let sources = FakeSources(.init(cache: [flashed: Data("{".utf8)], oryx: try Fixture.oryx.data))
        let current = CurrentLayout(loader: sources.loader)
        var failures: [[String]] = []
        current.onFailure = { failures.append($0) }
        current.keyboardRuns(firmware)
        await current.settle()
        #expect(current.state.layout?.id == flashed)
        #expect(failures.count == 1)
        #expect(failures.first?.map { $0.prefix { $0 != ":" } } == ["cache"])
    }
}
