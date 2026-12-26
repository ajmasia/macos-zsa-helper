import AppKit

/// Whether macOS is asking for the area or the window of a screenshot. Finding out needs no permission, as
/// only the owner of the windows is read.
@MainActor
enum Screenshot {
    /// The tool that asks has windows only meanwhile. The app of macOS for screenshots is no sign of it: it
    /// keeps one as big as the screen long afterwards.
    static var isBeingTaken: Bool {
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[CFString: Any]] ?? []
        return windows.contains { $0[kCGWindowOwnerName] as? String == "screencapture" }
    }
}
