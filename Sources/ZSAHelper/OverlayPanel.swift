import AppKit
import ZSAHelperCore

/// The floating keyboard. It never takes focus, clicks go through it, and it shows on every Space and
/// over full-screen apps.
@MainActor
final class OverlayPanel {
    private static let fade: TimeInterval = 0.12
    /// Distance to the bottom edge of the screen, above the Dock.
    private static let margin: CGFloat = 48

    private let view = OverlayView(frame: NSRect(origin: .zero, size: OverlayView.size))
    private let panel: NSPanel
    private var isShown = false
    private var opacity: CGFloat = 1

    init() {
        panel = NSPanel(
            contentRect: view.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true
        )
        panel.contentView = view
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.alphaValue = 0
        panel.setAccessibilityElement(false)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(screenChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(screenChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
    }

    /// A pinned overlay follows the focus to another screen, and stays in place when screens change.
    @objc private func screenChanged() {
        if isShown { place() }
    }

    func apply(_ settings: Settings) {
        opacity = settings.opacity
        if isShown { panel.alphaValue = opacity }
        guard view.scale != settings.scale else { return }
        view.scale = settings.scale
        panel.setContentSize(view.frame.size)
        view.displayIfNeeded()
        panel.invalidateShadow()
        if isShown { place() }
    }

    func show(_ content: OverlayModel.Content, isVisible: Bool) {
        if content != view.content {
            view.content = content
            // Its shape changes between a layer and a message, and the shadow follows it.
            view.displayIfNeeded()
            panel.invalidateShadow()
        }
        if isVisible { place() }
        guard isVisible != isShown else { return }
        isShown = isVisible
        if isVisible { panel.orderFrontRegardless() }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.fade
            panel.animator().alphaValue = isVisible ? opacity : 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.isShown else { return }
                self.panel.orderOut(nil)
            }
        }
    }

    /// On the screen with the focus, which is what macOS calls the main one.
    private func place() {
        guard let area = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(
            x: (area.midX - panel.frame.width / 2).rounded(), y: (area.minY + Self.margin).rounded()
        ))
    }
}
