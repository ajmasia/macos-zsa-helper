import AppKit
import ZSAHelperCore

/// The menu bar icon and its menu.
@MainActor
final class StatusMenu: NSObject {
    var onRefresh: (() -> Void)?
    var onTogglePin: (() -> Void)?

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private var statusItems: [NSMenuItem] = []
    private let pinItem = NSMenuItem(title: "Pin Overlay", action: #selector(togglePin), keyEquivalent: "k")
    private let layersItem = NSMenuItem(title: "Layers", action: nil, keyEquivalent: "")
    private let refreshItem = NSMenuItem(title: "Refresh Layout", action: #selector(refresh), keyEquivalent: "r")

    override init() {
        super.init()
        item.button?.image = .menuBar
        menu.autoenablesItems = false
        layersItem.submenu = NSMenu()
        layersItem.submenu?.autoenablesItems = false
        refreshItem.target = self
        pinItem.target = self
        pinItem.keyEquivalentModifierMask = [.control, .option, .command]
        menu.items = [
            .separator(),
            pinItem,
            .separator(),
            layersItem,
            refreshItem,
            .separator(),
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

    @objc private func refresh() {
        onRefresh?()
    }
}

extension NSImage {
    /// A template, so macOS gives it the colour of the menu bar.
    fileprivate static var menuBar: NSImage {
        let size = NSSize(width: KeyboardGlyph.side, height: KeyboardGlyph.side)
        let image = NSImage(size: size, flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            KeyboardGlyph.keys.forEach(context.addPath)
            context.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "ZSA Helper"
        return image
    }
}
