import AppKit
import SwiftUI

/// The settings window, with the tabs in its toolbar like other Mac apps.
@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    private static let appearance = "Appearance"
    private static let shortcuts = "Shortcuts"
    private static let size = NSSize(width: 600, height: 560)

    private let model: SettingsModel
    private let shortcuts = ShortcutsModel()
    private let onClose: () -> Void
    private let tabs = SettingsTabs()
    private let window: NSWindow

    init(model: SettingsModel, onClose: @escaping () -> Void) {
        self.model = model
        self.onClose = onClose
        tabs.tabStyle = .toolbar
        window = EscapableWindow(contentViewController: tabs)
        super.init()
        add(GeneralSettings(model: model), title: "General", symbol: "gearshape")
        add(LayerSettings(model: model), title: "Layers", symbol: "square.3.layers.3d")
        add(AppearanceSettings(model: model), title: Self.appearance, symbol: "paintpalette")
        add(ShortcutsSettings(model: shortcuts, keyboard: model), title: Self.shortcuts, symbol: "command")
        add(StatusSettings(model: model), title: "Status", symbol: "info.circle")
        shortcuts.onRecording = { model.isRecordingEntry = $0 }
        tabs.onSelect = { [weak self] in self?.tabChanged() }
        // Minimized, it would keep the app active without a window to type in.
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.setContentSize(Self.size)
        window.center()
    }

    var isOpen: Bool { window.isVisible }

    func open() {
        // The app has no Dock icon, so macOS does not bring it forward by itself.
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        tabChanged()
    }

    /// Opens the list of shortcuts, ready to search. When it already is in front, closes it.
    func toggleShortcuts() {
        // What is being written in a sheet is not lost.
        if window.attachedSheet != nil { return open() }
        if window.isKeyWindow, tabs.selectedTitle == Self.shortcuts { return window.close() }
        tabs.select(Self.shortcuts)
        shortcuts.startSearching()
        open()
    }

    func windowWillClose(_ notification: Notification) {
        model.actions.preview(false, .settingsWindow)
        shortcuts.watch(false)
        // The window is still open until this returns.
        Task { onClose() }
    }

    private func tabChanged() {
        shortcuts.watch(window.isVisible && tabs.selectedTitle == Self.shortcuts)
        model.actions.preview(window.isVisible && tabs.selectedTitle == Self.appearance, .settingsWindow)
    }

    private func add(_ view: some View, title: String, symbol: String) {
        let controller = NSHostingController(rootView: view.frame(width: Self.size.width, height: Self.size.height))
        controller.title = title
        let item = NSTabViewItem(viewController: controller)
        item.label = title
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        tabs.addTabViewItem(item)
    }
}

/// Escape closes it, unless what has the keyboard uses that key.
private final class EscapableWindow: NSWindow {
    override func cancelOperation(_ sender: Any?) { performClose(sender) }
}

private final class SettingsTabs: NSTabViewController {
    var onSelect: (() -> Void)?
    var selectedTitle: String? { tabViewItems[selectedTabViewItemIndex].label }

    func select(_ title: String) {
        if let index = tabViewItems.firstIndex(where: { $0.label == title }) { selectedTabViewItemIndex = index }
    }

    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        onSelect?()
    }
}
