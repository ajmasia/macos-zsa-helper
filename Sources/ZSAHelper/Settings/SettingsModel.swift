import Observation
import ServiceManagement
import ZSAHelperCore

/// What the settings window shows and changes.
@MainActor
@Observable
final class SettingsModel {
    var settings: Settings {
        didSet {
            guard settings != oldValue else { return }
            store.save(settings)
            onChange?()
        }
    }

    /// While a new shortcut is being typed, the current one must not act.
    var isRecordingShortcut = false {
        didSet {
            if isRecordingShortcut != oldValue { onRecording?() }
        }
    }

    /// macOS rejected the shortcut.
    var shortcutFailed = false

    private(set) var details: [StatusText.Detail] = []
    private(set) var layout: Layout?
    private(set) var loginItem = SMAppService.mainApp.status
    private(set) var loginItemError: String?

    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored var onRecording: (() -> Void)?
    @ObservationIgnored private let store = SettingsStore()

    init() {
        settings = store.load()
    }

    func update(status: KeyboardStatus, layout state: CurrentLayout.State, base: Int?) {
        let details = StatusText.details(for: status, layout: state, base: base)
        if details != self.details { self.details = details }
        if state.layout != layout { layout = state.layout }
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
