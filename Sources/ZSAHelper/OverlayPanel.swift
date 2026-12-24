import AppKit
import ZSAHelperCore

/// The floating keyboard. It never takes focus, clicks go through it, and it shows on every Space and
/// over full-screen apps.
@MainActor
final class OverlayPanel {
    private static let opacity: CGFloat = 0.92
    private static let fade: TimeInterval = 0.12
    /// Distance to the bottom edge of the screen, above the Dock.
    private static let margin: CGFloat = 48

    private let view = OverlayView(frame: NSRect(origin: .zero, size: OverlayView.size))
    private let panel: NSPanel
    private var isShown = false

    init() {
        panel = NSPanel(
            contentRect: view.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true
        )
        panel.contentView = view
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.alphaValue = 0
        panel.setAccessibilityElement(false)
    }

    func show(_ content: OverlayModel.Content, isVisible: Bool) {
        if content != view.content {
            view.content = content
            // Its shape changes between a layer and a message, and the shadow follows it.
            view.displayIfNeeded()
            panel.invalidateShadow()
        }
        guard isVisible != isShown else { return }
        isShown = isVisible
        if isVisible {
            place()
            panel.orderFrontRegardless()
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.fade
            panel.animator().alphaValue = isVisible ? Self.opacity : 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.isShown else { return }
                self.panel.orderOut(nil)
            }
        }
    }

    /// On the main screen, which is the one with the menu bar.
    private func place() {
        guard let area = NSScreen.screens.first?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(
            x: (area.midX - panel.frame.width / 2).rounded(), y: (area.minY + Self.margin).rounded()
        ))
    }
}
