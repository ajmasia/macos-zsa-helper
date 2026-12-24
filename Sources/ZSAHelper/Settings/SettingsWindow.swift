import AppKit
import SwiftUI

/// The settings window, with the tabs in its toolbar like other Mac apps.
@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    /// Called with whether the overlay is being changed and should be on screen.
    var onPreview: ((Bool) -> Void)?

    private static let size = NSSize(width: 500, height: 560)

    private let tabs = SettingsTabs()
    private let window: NSWindow

    init(model: SettingsModel) {
        tabs.tabStyle = .toolbar
        window = NSWindow(contentViewController: tabs)
        super.init()
        add(GeneralSettings(model: model), title: "General", symbol: "gearshape")
        add(AppearanceSettings(model: model), title: "Appearance", symbol: "paintpalette")
        add(StatusSettings(model: model), title: "Status", symbol: "info.circle")
        tabs.onSelect = { [weak self] in self?.updatePreview() }
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.setContentSize(Self.size)
        window.center()
    }

    func open() {
        // The app has no Dock icon, so macOS does not bring it forward by itself.
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        updatePreview()
    }

    func windowWillClose(_ notification: Notification) {
        onPreview?(false)
    }

    func windowDidMiniaturize(_ notification: Notification) {
        onPreview?(false)
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        updatePreview()
    }

    private func updatePreview() {
        onPreview?(window.isVisible && tabs.selectedTabViewItemIndex == 1)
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

    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        onSelect?()
    }
}
