import AppKit
import Carbon.HIToolbox
import Network
import os
import ZSAHelperCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let keyboardLog = Logger(subsystem: "dev.ajmasia.zsa-helper", category: "keyboard")
    private let layoutLog = Logger(subsystem: "dev.ajmasia.zsa-helper", category: "layout")
    private let shortcutLog = Logger(subsystem: "dev.ajmasia.zsa-helper", category: "shortcut")
    private let connection = KeyboardConnection(transport: IOKitTransport())
    private let layout = CurrentLayout(loader: LayoutLoader(sources: .onThisMac))
    private let network = NWPathMonitor()
    private let overlay = OverlayModel()
    private let overlayPanel = OverlayPanel()
    private lazy var pinShortcut = GlobalShortcut { [overlay] in overlay.togglePin() }
    private var menu: StatusMenu?
    private var lastLink: KeyboardStatus.Link?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = StatusMenu()
        self.menu = menu
        menu.onRefresh = { [layout] in layout.refresh() }
        menu.onTogglePin = { [overlay] in overlay.togglePin() }
        overlay.onChange = { [weak self] in self?.updateOverlay() }
        layout.onChange = { [weak self] in
            self?.logLayout()
            self?.update()
        }
        layout.onFailure = { [layoutLog] failures in
            layoutLog.error("Layout failures: \(failures.joined(separator: "; "), privacy: .public)")
        }
        connection.onChange = { [weak self] status in
            self?.logLink(of: status)
            self?.layout.keyboardRuns(status.firmware)
            self?.update()
        }
        connection.onKey = { [overlay] in overlay.handle($0) }
        network.pathUpdateHandler = { [weak self] path in
            guard path.status == .satisfied else { return }
            MainActor.assumeIsolated { self?.layout.networkReturned() }
        }
        let error = pinShortcut.register(keyCode: kVK_ANSI_K, modifiers: controlKey | optionKey | cmdKey)
        if error != noErr { shortcutLog.error("Shortcut not registered: \(error)") }
        update()
        network.start(queue: .main)
        connection.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        network.cancel()
        connection.stop()
        pinShortcut.unregister()
    }

    private func update() {
        menu?.show(connection.status, layout: layout)
        overlay.update(status: connection.status, layout: layout.state)
    }

    private func updateOverlay() {
        overlayPanel.show(overlay.content, isVisible: overlay.isVisible)
        menu?.showPin(overlay.isPinned)
    }

    /// Only connection changes are logged, never layers or key presses.
    private func logLink(of status: KeyboardStatus) {
        guard status.link != lastLink else { return }
        lastLink = status.link
        keyboardLog.notice("Keyboard: \(String(describing: status.link), privacy: .public)")
    }

    private func logLayout() {
        guard !layout.isLoading, case .loaded(let loaded) = layout.state else { return }
        let id = loaded.layout.id
        layoutLog.notice("""
            Layout \(id.layout, privacy: .public)/\(id.revision, privacy: .public) \
            from \(loaded.source.rawValue, privacy: .public)
            """)
    }
}

extension LayoutSources {
    fileprivate static var onThisMac: LayoutSources {
        // Not in Caches: macOS may empty that folder, and layouts must work without a network.
        let support = URL.applicationSupportDirectory
        return LayoutSources(
            cache: LayoutCache(folder: support.appending(path: "dev.ajmasia.zsa-helper/Layouts")),
            keymapp: KeymappCache(file: support.appending(path: ".keymapp/keymapp.sqlite3"))
        )
    }
}
