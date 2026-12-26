import AppKit
import Observation
import ServiceManagement
import ZSAHelperCore

/// What the settings window and the panel of the menu bar show and change.
@MainActor
@Observable
final class SettingsModel {
    /// What the panel can do besides changing the settings.
    struct Actions {
        var togglePin: () -> Void = {}
        var refreshLayout: () -> Void = {}
        var openSettings: () -> Void = {}
        /// Whether the look of the overlay is being changed.
        var preview: (Bool, OverlayModel.Preview) -> Void = { _, _ in }
    }

    /// The ones that work in every app.
    enum GlobalAction: CaseIterable {
        case pin, list
    }

    var settings: Settings {
        didSet {
            guard settings != oldValue else { return }
            store.save(settings)
            onChange?()
        }
    }

    /// While a new shortcut is being typed, the current ones must not act.
    var recordingShortcut: GlobalAction? {
        didSet {
            if recordingShortcut != oldValue { onRecording?() }
        }
    }

    /// The same, for the keys of an entry in the list of shortcuts.
    var isRecordingEntry = false {
        didSet {
            if isRecordingEntry != oldValue { onRecording?() }
        }
    }

    /// The next key pressed on the keyboard is the one that shows a layer for a moment.
    var isRecordingPeekKey = false

    /// The ones macOS rejected.
    var failedShortcuts: Set<GlobalAction> = []

    var isPinned = false
    private(set) var isConnected = false
    private(set) var canRefresh = false
    /// The state of the keyboard, without its connection.
    private(set) var lines: [String] = []
    private(set) var details: [StatusText.Detail] = []
    private(set) var layout: Layout?
    /// To say which keys of the keyboard press a shortcut.
    private(set) var routes: KeyRoutes?
    private(set) var screens: [OverlayScreen] = []
    private(set) var loginItem = SMAppService.mainApp.status
    private(set) var loginItemError: String?

    @ObservationIgnored private var activeLayer: Int?
    @ObservationIgnored private var base: Int?
    @ObservationIgnored var actions = Actions()
    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored var onRecording: (() -> Void)?
    @ObservationIgnored private let store = SettingsStore()

    init() {
        settings = store.load()
    }

    func refreshScreens() {
        screens = NSScreen.screens.compactMap(\.overlayScreen)
    }

    /// The chosen one, while it is not connected.
    var unpluggedScreen: OverlayScreen? {
        settings.screen.flatMap { chosen in screens.contains { $0.id == chosen.id } ? nil : chosen }
    }

    /// By its id: its name may have changed since it was chosen.
    var chosenScreenID: String? {
        get { settings.screen?.id }
        set {
            guard newValue != settings.screen?.id else { return }
            settings.screen = screens.first { $0.id == newValue }
        }
    }

    func update(status: KeyboardStatus, layout current: CurrentLayout, base: Int?) {
        let state = current.state
        if case .connected = status.link { isConnected = true } else { isConnected = false }
        let lines = StatusText.lines(for: status, layout: state)
        self.lines = isConnected ? Array(lines.dropFirst()) : lines
        canRefresh = state != .none && !current.isLoading
        details = StatusText.details(for: status, layout: state, base: base)
        if state.layout != layout || base != self.base {
            layout = state.layout
            routes = layout.map { KeyRoutes(layout: $0, base: base ?? $0.layers.first?.index ?? 0) }
        }
        activeLayer = status.layer
        self.base = base
        if !isConnected { isRecordingPeekKey = false }
    }

    /// Only used while a key is being chosen. The ones that click are for the buttons of the window.
    func handle(_ event: KeyEvent) {
        guard isRecordingPeekKey, event.isDown, let layout, let key = VoyagerGeometry.index(of: event.key),
              !layout.isMouseButton(key, onLayer: activeLayer ?? base ?? 0, base: base ?? 0)
        else { return }
        settings.setPeekKey(key, in: layout.id)
        isRecordingPeekKey = false
    }

    /// The user can also change it in System Settings.
    func refreshLoginItem() {
        loginItem = SMAppService.mainApp.status
    }

    var opensAtLogin: Bool {
        get { loginItem == .enabled || loginItem == .requiresApproval }
        set {
            do {
                if newValue {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                loginItemError = nil
            } catch {
                loginItemError = error.localizedDescription
            }
            refreshLoginItem()
        }
    }
}
