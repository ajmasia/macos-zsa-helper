import AppKit
import Carbon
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
    private let activeLayer = ActiveLayerName()
    private let baseLayerMemory = BaseLayerMemory()
    private let settings = SettingsModel()
    private lazy var settingsWindow = SettingsWindow(model: settings) { [weak self] in self?.returnFocus() }
    private lazy var pinShortcut = GlobalShortcut(id: 1) { [overlay] in overlay.togglePin() }
    private lazy var listShortcut = GlobalShortcut(id: 2) { [weak self] in self?.toggleShortcuts() }
    private var statusItem: StatusItem?
    private var lastLink: KeyboardStatus.Link?

    func applicationDidFinishLaunching(_ notification: Notification) {
        settings.actions = .init(
            togglePin: { [overlay] in overlay.togglePin() },
            refreshLayout: { [layout] in layout.refresh() },
            openSettings: { [weak self] in self?.openSettings() },
            preview: { [overlay] in overlay.preview($0, from: $1) }
        )
        statusItem = StatusItem(model: settings) { [weak self] in self?.panelClosed() }
        NSApp.mainMenu = .settings(target: self, open: #selector(openSettings))
        settings.onChange = { [weak self] in self?.applySettings() }
        settings.onRecording = { [weak self] in self?.registerShortcuts() }
        overlay.isTakingScreenshot = { Screenshot.isBeingTaken }
        baseLayerMemory.onReturn = { [connection] in connection.moveToLayer($0) }
        activeLayer.onChange = { [weak self] in self?.updateMenuBar() }
        // Password fields turn on this protection of macOS, which is the same for every app.
        overlay.isTypingPassword = { IsSecureEventInputEnabled() }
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
        connection.onKey = { [overlay, settings] in
            overlay.handle($0)
            settings.handle($0)
        }
        network.pathUpdateHandler = { [weak self] path in
            guard path.status == .satisfied else { return }
            MainActor.assumeIsolated { self?.layout.networkReturned() }
        }
        overlayPanel.onDrop = { [settings] place, screen in
            settings.settings.overlayDropped(at: place, on: screen?.overlayScreen)
        }
        applySettings()
        update()
        network.start(queue: .main)
        connection.start()
        if UserDefaults.standard.isFirstUse() { openSettings() }
    }

    /// Opening the app again while it runs, from Applications or Spotlight. Without a Dock icon nothing else would
    /// happen, and the icon of the menu bar may be hidden behind the notch.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openSettings()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        network.cancel()
        connection.stop()
        pinShortcut.unregister()
        listShortcut.unregister()
    }

    private func update() {
        overlay.update(status: connection.status, layout: layout.state)
        baseLayerMemory.update(status: connection.status, layout: layout.state, resting: overlay.restingLayer)
        updateDetails()
        updateMenuBar()
    }

    private func updateDetails() {
        let base = overlay.currentBase
        settings.update(status: connection.status, layout: layout, base: base)
        activeLayer.update(status: connection.status, layout: layout.state, base: base, settings: settings.settings)
    }

    private func updateMenuBar() {
        statusItem?.show(
            settings.settings.menuBarStyle, layer: activeLayer.name, isConnected: settings.isConnected
        )
    }

    private func applySettings() {
        let settings = settings.settings
        overlayPanel.apply(settings)
        overlay.settings = settings
        baseLayerMemory.isOn = settings.bringsBackBaseLayer
        registerShortcuts()
        updateMenuBar()
        updateDetails()
    }

    private func registerShortcuts() {
        // One may take the keys the other has just left.
        pinShortcut.unregister()
        listShortcut.unregister()
        register(pinShortcut, as: settings.settings.pinShortcut, for: .pin)
        register(listShortcut, as: settings.settings.listShortcut, for: .list)
    }

    private func register(_ global: GlobalShortcut, as shortcut: KeyShortcut?, for action: SettingsModel.GlobalAction) {
        let isRecording = settings.recordingShortcut != nil || settings.isRecordingEntry
        let error = global.register(isRecording ? nil : shortcut)
        if error == noErr {
            settings.failedShortcuts.remove(action)
        } else {
            settings.failedShortcuts.insert(action)
            shortcutLog.error("Shortcut not registered: \(error)")
        }
    }

    private func toggleShortcuts() {
        statusItem?.close()
        settingsWindow.toggleShortcuts()
    }

    @objc private func openSettings() {
        statusItem?.close()
        settingsWindow.open()
    }

    private func panelClosed() {
        overlay.preview(false, from: .menuBarPanel)
        returnFocus()
    }

    /// Gives the focus back to the app that had it before opening the panel or the settings.
    private func returnFocus() {
        if NSApp.isActive, !settingsWindow.isOpen { NSApp.hide(nil) }
    }

    private func updateOverlay() {
        overlayPanel.show(overlay.content, pressedKeys: overlay.pressedKeys, isVisible: overlay.isVisible,
                          atOnce: overlay.hidesAtOnce)
        settings.isPinned = overlay.isPinned
        baseLayerMemory.update(status: connection.status, layout: layout.state, resting: overlay.restingLayer)
        updateDetails()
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

extension NSMenu {
    /// An app without a Dock icon never shows its main menu, but its shortcuts work in its windows.
    fileprivate static func settings(target: AnyObject, open: Selector) -> NSMenu {
        func submenu(_ items: [NSMenuItem]) -> NSMenuItem {
            let item = NSMenuItem()
            item.submenu = NSMenu()
            item.submenu?.items = items
            return item
        }
        let settings = NSMenuItem(title: "Preferences…", action: open, keyEquivalent: ",")
        settings.target = target
        let menu = NSMenu()
        menu.items = [
            submenu([
                settings,
                NSMenuItem(title: "Quit ZSA Helper", action: #selector(NSApplication.terminate), keyEquivalent: "q"),
            ]),
            submenu([
                NSMenuItem(title: "Cut", action: #selector(NSText.cut), keyEquivalent: "x"),
                NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
                NSMenuItem(title: "Paste", action: #selector(NSText.paste), keyEquivalent: "v"),
                NSMenuItem(title: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a"),
            ]),
            submenu([
                NSMenuItem(title: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w"),
            ]),
        ]
        return menu
    }
}
