import AppKit
import ZSAHelperCore

/// The menu bar icon and its menu.
@MainActor
final class StatusMenu {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private var statusItems: [NSMenuItem] = []

    init() {
        item.button?.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "ZSA Helper")
        menu.autoenablesItems = false
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "Quit ZSA Helper", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"
        ))
        item.menu = menu
    }

    /// Updates the lines in place, so an open menu follows the keyboard live.
    func show(_ status: KeyboardStatus) {
        let lines = StatusText.lines(for: status)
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
        item.button?.appearsDisabled = !isConnected
        item.button?.toolTip = lines.first
    }
}
