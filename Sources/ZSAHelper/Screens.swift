import AppKit
import ColorSync
import ZSAHelperCore

extension NSScreen {
    /// Nil for a screen that macOS cannot tell apart, which cannot be chosen.
    var overlayScreen: OverlayScreen? {
        guard let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let uuid = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue(),
              let id = CFUUIDCreateString(nil, uuid) as String?
        else { return nil }
        return OverlayScreen(id: id, name: localizedName)
    }

    /// The one for the overlay. `main` is the one with the focus, and the first one has the menu bar.
    static func forOverlay(_ chosen: OverlayScreen?) -> NSScreen? {
        let focused = main.flatMap(screens.firstIndex)
        return OverlayScreen.index(for: chosen, in: screens.map(\.overlayScreen?.id), focused: focused)
            .map { screens[$0] }
    }

    static func under(_ frame: NSRect) -> NSScreen? {
        OverlayScreen.index(under: frame, in: screens.map(\.frame)).map { screens[$0] }
    }
}
