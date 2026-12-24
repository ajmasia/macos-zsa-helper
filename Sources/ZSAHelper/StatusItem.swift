import AppKit
import SwiftUI
import ZSAHelperCore

/// The menu bar item and the panel it opens.
@MainActor
final class StatusItem: NSObject, NSPopoverDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private let onClose: () -> Void

    init(model: SettingsModel, onClose: @escaping () -> Void) {
        self.onClose = onClose
        super.init()
        let controller = NSHostingController(rootView: QuickPanel(model: model))
        controller.sizingOptions = .preferredContentSize
        popover.contentViewController = controller
        popover.behavior = .transient
        popover.delegate = self
        item.button?.target = self
        item.button?.action = #selector(toggle)
        show(.icon, layer: nil, isConnected: false)
    }

    func show(_ style: Settings.MenuBarStyle, layer: String?, isConnected: Bool) {
        item.button?.image = MenuBarImage.make(style, layer: layer)
        item.button?.appearsDisabled = !isConnected
    }

    func close() {
        popover.performClose(nil)
    }

    @objc private func toggle() {
        guard let button = item.button else { return }
        if popover.isShown { return close() }
        // Only the active app is told about clicks outside its panel, which close it.
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    func popoverDidClose(_ notification: Notification) {
        onClose()
    }
}
