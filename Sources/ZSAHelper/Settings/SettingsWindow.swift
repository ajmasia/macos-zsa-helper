import AppKit
import SwiftUI

/// The settings window, with the tabs in its toolbar like other Mac apps.
@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    private static let appearance = "Appearance"
    private static let size = NSSize(width: 480, height: 440)

    private let model: SettingsModel
    private let onClose: () -> Void
    private let tabs = SettingsTabs()
    private let window: NSWindow

    init(model: SettingsModel, onClose: @escaping () -> Void) {
        self.model = model
        self.onClose = onClose
        tabs.tabStyle = .toolbar
        window = NSWindow(contentViewController: tabs)
        super.init()
        add(GeneralSettings(model: model), title: "General", symbol: "gearshape")
        add(LayerSettings(model: model), title: "Layers", symbol: "square.3.layers.3d")
        add(AppearanceSettings(model: model), title: Self.appearance, symbol: "paintpalette")
        add(StatusSettings(model: model), title: "Status", symbol: "info.circle")
        tabs.onSelect = { [weak self] in self?.updatePreview() }
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.setContentSize(Self.size)
        window.center()
    }

    var isOpen: Bool { window.isVisible || window.isMiniaturized }

    func open() {
        // The app has no Dock icon, so macOS does not bring it forward by itself.
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        updatePreview()
    }

    func windowWillClose(_ notification: Notification) {
        model.actions.preview(false, .settingsWindow)
        // The window is still open until this returns.
        Task { onClose() }
    }

    func windowDidMiniaturize(_ notification: Notification) {
        model.actions.preview(false, .settingsWindow)
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        updatePreview()
    }

    private func updatePreview() {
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

private final class SettingsTabs: NSTabViewController {
    var onSelect: (() -> Void)?
    var selectedTitle: String? { tabViewItems[selectedTabViewItemIndex].label }

    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        onSelect?()
    }
}
