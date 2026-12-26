import Foundation
import Observation
import ZSAHelperCore

/// The shortcuts found on this Mac, which it only reads, and only while they are on screen, and what the user has
/// changed in the list.
@MainActor
@Observable
final class ShortcutsModel {
    var search = ""
    var showsHidden = false
    var edits: ShortcutEdits {
        didSet {
            if edits != oldValue { store.save(edits) }
        }
    }
    /// Changes when the search has to take the keyboard.
    private(set) var searchRequests = 0
    private(set) var karabinerProblem: KarabinerShortcuts.Problem?

    private var karabiner: [ShortcutItem] = []
    private var mac: [ShortcutItem] = []

    @ObservationIgnored var onRecording: ((Bool) -> Void)?
    @ObservationIgnored private let store: ShortcutEditsStore
    @ObservationIgnored private var watching: Task<Void, Never>?
    @ObservationIgnored private var last: Sources?

    private struct Sources: Equatable {
        let karabiner: Data?
        let isKarabinerThere: Bool
        let mac: NSDictionary?
    }

    init(store: ShortcutEditsStore = ShortcutEditsStore()) {
        self.store = store
        edits = store.load()
    }

    var hasKarabinerShortcuts: Bool { !karabiner.isEmpty }
    var karabinerRows: [ShortcutRow] { visible(edits.rows(for: karabiner, from: .karabiner)) }
    var macRows: [ShortcutRow] { visible(edits.rows(for: mac, from: .mac)) }

    var ownRows: [(group: String, rows: [ShortcutRow])] {
        edits.ownRows.map { ($0.group, visible($0.rows)) }.filter { !$0.rows.isEmpty }
    }

    /// Of the ones that are still on this Mac.
    var hiddenCount: Int {
        (edits.rows(for: karabiner, from: .karabiner) + edits.rows(for: mac, from: .mac)).count { $0.isHidden }
    }

    private func visible(_ rows: [ShortcutRow]) -> [ShortcutRow] {
        rows.filter { (showsHidden || !$0.isHidden) && $0.item.matches(search) }
    }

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
