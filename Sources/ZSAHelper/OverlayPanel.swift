import AppKit
import ZSAHelperCore

/// The floating keyboard. It never takes focus, clicks go through it unless it can be dragged, and it shows
/// on every Space and over full-screen apps.
@MainActor
final class OverlayPanel {
    private static let fade: TimeInterval = 0.12

    /// Called when it has been dragged to another place, with the screen only if it is another one.
    var onDrop: ((OverlayPosition.Place, NSScreen?) -> Void)?

    private let view = OverlayView(frame: NSRect(origin: .zero, size: OverlayView.size))
    private let panel: NSPanel
    private let capsLock = CapsLock()
    private var isShown = false
    private var opacity: CGFloat = 1
    /// The chosen one; on a small screen the overlay may be smaller.
    private var scale: CGFloat = 1
    private var position = OverlayPosition.preset(.bottomCenter)
    private var screen: OverlayScreen?
    /// From the corner of the overlay to the pointer, while it is being dragged.
    private var grip: CGVector?
    /// Not the one it would show on now: the focus may have moved since.
    private var screenBeforeDragging: NSScreen?
    /// A click alone does not change its place.
    private var hasMoved = false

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
        view.onMouse = { [weak self] in self?.drag($0) }
        capsLock.onChange = { [view] in view.isCapsLockOn = $0 }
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
        scale = settings.scale
        position = settings.position
        screen = settings.screen
        panel.ignoresMouseEvents = !settings.movesByDragging
        if !settings.movesByDragging { grip = nil }
        if view.showsKeysOnly != settings.showsKeysOnly {
            view.showsKeysOnly = settings.showsKeysOnly
            updateShadow()
        }
        if isShown { place() }
    }

    func show(_ content: OverlayModel.Content, pressedKeys: Set<Int>, isVisible: Bool, atOnce: Bool) {
        view.pressedKeys = pressedKeys
        if content != view.content {
            view.content = content
            updateShadow()
        }
        capsLock.isFollowed = isVisible && view.hasCapsLockKey
        if isVisible { place() }
        // Also while it was already fading out.
        if atOnce, !isVisible { panel.orderOut(nil) }
        guard isVisible != isShown else { return }
        if !isVisible { drop() }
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

    private func drag(_ phase: OverlayView.Mouse) {
        let pointer = NSEvent.mouseLocation
        switch phase {
        case .pressed:
            // While fading out it is no longer there to be moved.
            guard isShown else { return }
            hasMoved = false
            screenBeforeDragging = .under(panel.frame)
            grip = CGVector(dx: pointer.x - panel.frame.minX, dy: pointer.y - panel.frame.minY)
        case .dragged:
            guard let grip else { return }
            hasMoved = true
            panel.setFrameOrigin(NSPoint(x: pointer.x - grip.dx, y: pointer.y - grip.dy))
        case .released:
            drop()
        }
    }

    /// Also when it hides while being dragged: the layer may be let go before the mouse.
    private func drop() {
        guard grip != nil else { return }
        grip = nil
        if hasMoved, let screen = NSScreen.under(panel.frame) {
            let place = OverlayPosition.Place(of: panel.frame, in: screen.visibleFrame)
            onDrop?(place, screen == screenBeforeDragging ? nil : screen)
        }
        // It may be partly off the screen, also when its place is the one it had.
        place()
    }

    /// The shadow follows the shape, which changes with what is drawn.
    private func updateShadow() {
        view.displayIfNeeded()
        panel.invalidateShadow()
    }

    private func place() {
        guard grip == nil, let area = NSScreen.forOverlay(screen)?.visibleFrame else { return }
        let placement = OverlayPlacement(size: OverlayView.size, scale: scale, position: position, in: area)
        if view.scale != placement.scale {
            view.scale = placement.scale
            panel.setContentSize(view.frame.size)
            updateShadow()
        }
        panel.setFrameOrigin(placement.origin)
    }
}
