import Foundation
import Observation
import ZSAHelperCore

/// The shortcuts found on this Mac. It only reads them, and only while they are on screen.
@MainActor
@Observable
final class ShortcutsModel {
    var search = ""
    /// Changes when the search has to take the keyboard.
    private(set) var searchRequests = 0
    private(set) var karabinerProblem: KarabinerShortcuts.Problem?

    private var karabiner: [ShortcutItem] = []
    private var mac: [ShortcutItem] = []

    @ObservationIgnored private var watching: Task<Void, Never>?
    @ObservationIgnored private var last: Sources?

    private struct Sources: Equatable {
        let karabiner: Data?
        let isKarabinerThere: Bool
        let mac: NSDictionary?
    }

    var foundInKarabiner: [ShortcutItem] { karabiner.filter { $0.matches(search) } }
    var foundInMac: [ShortcutItem] { mac.filter { $0.matches(search) } }
    var hasKarabinerShortcuts: Bool { !karabiner.isEmpty }

    func startSearching() {
        search = ""
        searchRequests += 1
    }

    /// Follows the changes made in Karabiner or in System Settings. Reading is quick, and Karabiner replaces its file
    /// each time it saves, which makes other ways of noticing it fragile.
    func watch(_ isOn: Bool) {
        guard isOn != (watching != nil) else { return }
        watching?.cancel()
        watching = nil
        guard isOn else { return }
        refresh()
        watching = Task { [weak self] in
            while (try? await Task.sleep(for: .seconds(2))) != nil { self?.refresh() }
        }
    }

    private func refresh() {
        let file = URL.homeDirectory.appending(path: ".config/karabiner/karabiner.json")
        let saved = UserDefaults(suiteName: "com.apple.symbolichotkeys")?.dictionary(forKey: "AppleSymbolicHotKeys")
        let sources = Sources(
            karabiner: try? Data(contentsOf: file),
            isKarabinerThere: FileManager.default.fileExists(atPath: file.path),
            mac: saved as NSDictionary?
        )
        guard sources != last else { return }
        last = sources
        mac = ShortcutItem.joiningRuns(MacShortcuts.main(saved: saved))
        do throws(KarabinerShortcuts.Problem) {
            guard let data = sources.karabiner else { throw sources.isKarabinerThere ? .unreadable : .notFound }
            karabiner = ShortcutItem.joiningRuns(try KarabinerShortcuts.all(in: data, macSaved: saved))
            karabinerProblem = nil
        } catch {
            karabiner = []
            karabinerProblem = error
        }
    }
}
