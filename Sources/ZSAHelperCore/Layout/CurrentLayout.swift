/// The layout of the connected keyboard. It follows the firmware, so flashing a new revision loads
/// its layout.
@MainActor
public final class CurrentLayout {
    public enum State: Equatable, Sendable {
        /// No keyboard has said which layout it runs.
        case none
        case loading(RevisionID)
        case loaded(LoadedLayout)
        case unavailable(RevisionID, OryxProblem)

        public var layout: Layout? {
            if case .loaded(let loaded) = self { loaded.layout } else { nil }
        }

        var problem: OryxProblem? {
            switch self {
            case .none, .loading: nil
            case .loaded(let loaded): loaded.refreshProblem
            case .unavailable(_, let problem): problem
            }
        }
    }

    /// Called when `state` or `isLoading` change.
    public var onChange: (@MainActor () -> Void)?
    /// Called with what failed, even if a layout is found in the end.
    public var onFailure: (@MainActor ([String]) -> Void)?

    public private(set) var state: State = .none
    public private(set) var isLoading = false

    private let loader: LayoutLoader
    private var flashed: RevisionID?
    /// The network returned during a request, which may still fail because of the old one.
    private var triesAgain = false
    /// Readable for tests.
    private(set) var task: Task<Void, Never>?

    public init(loader: LayoutLoader) {
        self.loader = loader
    }

    /// The layout stays when the keyboard leaves, ready for its return, but not when the keyboard
    /// runs a firmware without one.
    public func keyboardRuns(_ firmware: KeyboardFirmware?) {
        switch firmware {
        case nil:
            return
        case .other, .silent:
            forget()
        case .oryx(let layout, let revision):
            guard let id = RevisionID(layout: layout, revision: revision) else { return forget() }
            guard id != flashed else { return }
            flashed = id
            state = .loading(id)
            load(id)
        }
    }

    private func forget() {
        guard flashed != nil else { return }
        task?.cancel()
        flashed = nil
        state = .none
        isLoading = false
        onChange?()
    }

    /// Tries again to get the flashed revision, if it is still missing or has no combos.
    public func networkReturned() {
        guard let flashed, state.layout?.id != flashed || state.layout?.combos == nil else { return }
        if isLoading {
            triesAgain = true
        } else if state.layout?.id == flashed {
            task?.cancel()
            task = Task { await addCombos(to: flashed) }
        } else {
            load(flashed)
        }
    }

    /// Downloads the layout again. The current one stays visible meanwhile.
    public func refresh() {
        guard let flashed else { return }
        load(flashed, refresh: true)
    }

    private func load(_ id: RevisionID, refresh: Bool = false) {
        task?.cancel()
        triesAgain = false
        isLoading = true
        onChange?()
        task = Task { [loader] in
            let result: State
            let failures: [String]
            do {
                let loaded = try await loader.load(id, refresh: refresh)
                result = .loaded(loaded)
                failures = loaded.failures
            } catch {
                let error = error as? LayoutUnavailable
                result = .unavailable(id, error?.problem ?? .unreachable)
                failures = error?.reasons ?? []
            }
            // A newer request has taken over.
            guard !Task.isCancelled else { return }
            if !failures.isEmpty { onFailure?(failures) }
            show(result, for: id)
            isLoading = false
            onChange?()
            if triesAgain {
                networkReturned()
            } else if case .loaded(let loaded) = state, loaded.source == .cache {
                await addCombos(to: id)
            }
        }
    }

    /// Versions before 0.2.0 saved the layout without its combos. The copy is good for everything else, so it is
    /// already on screen, and nobody is told if this fails: it is tried again the next time.
    private func addCombos(to id: RevisionID) async {
        guard state.layout?.id == id, state.layout?.combos == nil, !isLoading,
              let complete = try? await loader.load(id, refresh: true), complete.source == .oryx, !Task.isCancelled
        else { return }
        state = .loaded(complete)
        onChange?()
    }

    private func show(_ result: State, for id: RevisionID) {
        // The layout on screen is right, even if there is no saved copy of it or a worse one.
        if result.problem != nil, case .loaded(var current) = state, current.layout.id == id {
            current.refreshProblem = result.problem
            state = .loaded(current)
        } else {
            state = result
        }
    }

    /// Waits for the requests in progress; for tests.
    func settle() async {
        while isLoading { await task?.value }
    }
}
