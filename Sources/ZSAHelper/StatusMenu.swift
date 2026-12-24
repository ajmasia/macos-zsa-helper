import AppKit
import ZSAHelperCore

/// The menu bar icon and its menu.
@MainActor
final class StatusMenu: NSObject {
    var onRefresh: (() -> Void)?
    var onTogglePin: (() -> Void)?
    var onSettings: (() -> Void)?

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private var statusItems: [NSMenuItem] = []
    private let pinItem = NSMenuItem(title: "Pin Overlay", action: #selector(togglePin), keyEquivalent: "")
    private let layersItem = NSMenuItem(title: "Layers", action: nil, keyEquivalent: "")
    private let refreshItem = NSMenuItem(title: "Refresh Layout", action: #selector(refresh), keyEquivalent: "r")
    private let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")

    override init() {
        super.init()
        showInMenuBar(.icon, layer: nil)
        menu.autoenablesItems = false
        layersItem.submenu = NSMenu()
        layersItem.submenu?.autoenablesItems = false
        refreshItem.target = self
        pinItem.target = self
        settingsItem.target = self
        menu.items = [
            .separator(),
            pinItem,
            .separator(),
            layersItem,
            refreshItem,
            .separator(),
            settingsItem,
            NSMenuItem(title: "Quit ZSA Helper", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"),
        ]
        item.menu = menu
    }

    /// Updates the lines in place, so an open menu follows the keyboard live.
    func show(_ status: KeyboardStatus, layout: CurrentLayout) {
        let lines = StatusText.lines(for: status, layout: layout.state)
        while statusItems.count > lines.count {
            menu.removeItem(statusItems.removeLast())
        }
        while statusItems.count < lines.count {
            let line = NSMenuItem()
            line.isEnabled = false
            menu.insertItem(line, at: statusItems.count)
            statusItems.append(line)
        }
        for (line, text) in zip(statusItems, lines) where line.title != text {
            line.title = text
        }

        var isConnected = false
        if case .connected = status.link { isConnected = true }
        // Until the firmware is read, the layout may be the one of another keyboard.
        let isKnown = isConnected && status.firmware != nil
        showLayers(isKnown ? layout.state.layout?.layers ?? [] : [], active: status.layer)
        refreshItem.isEnabled = layout.state != .none && !layout.isLoading
        item.button?.appearsDisabled = !isConnected
        item.button?.toolTip = lines.first
    }

    func showPin(_ isPinned: Bool) {
        pinItem.state = isPinned ? .on : .off
    }

    func showPinShortcut(_ shortcut: KeyShortcut?) {
        // Menus only draw the shortcuts of single characters.
        let key = shortcut?.key.count == 1 ? shortcut?.key.lowercased() : nil
        pinItem.keyEquivalent = key ?? ""
        pinItem.keyEquivalentModifierMask = shortcut?.modifiers.eventFlags ?? []
    }

    func showInMenuBar(_ style: Settings.MenuBarStyle, layer: String?) {
        item.button?.image = MenuBarImage.make(style, layer: layer)
    }

    private func showLayers(_ layers: [Layout.Layer], active: Int?) {
        guard let submenu = layersItem.submenu else { return }
        layersItem.isHidden = layers.isEmpty
        if submenu.items.map(\.title) != layers.map(\.title) || submenu.items.map(\.tag) != layers.map(\.index) {
            submenu.items = layers.map { layer in
                let item = NSMenuItem(title: layer.title, action: nil, keyEquivalent: "")
                item.tag = layer.index
                item.isEnabled = false
                return item
            }
        }
        for item in submenu.items {
            item.state = item.tag == active ? .on : .off
        }
    }

    @objc private func togglePin() {
        onTogglePin?()
    }

    @objc private func openSettings() {
        onSettings?()
    }

    @objc private func refresh() {
        onRefresh?()
    }
}
