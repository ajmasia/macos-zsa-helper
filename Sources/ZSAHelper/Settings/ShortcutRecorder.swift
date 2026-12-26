import AppKit
import SwiftUI
import ZSAHelperCore

/// A button that takes the next shortcut typed. Escape cancels and Delete leaves none.
struct ShortcutRecorder: View {
    @Binding var shortcut: KeyShortcut?
    @Binding var isRecording: Bool
    @ViewState private var monitor: Any?

    var body: some View {
        HStack {
            Button(title) { isRecording ? stop() : start() }
                .monospacedDigit()
            if shortcut != .standard, !isRecording {
                Button("Restore Default", systemImage: "arrow.uturn.backward") { shortcut = .standard }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Restore \(KeyShortcut.standard.title)")
            }
        }
        .onDisappear(perform: stop)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    private var title: String {
        if isRecording { return "Type a shortcut…" }
        return shortcut?.title ?? "None"
    }

    private func start() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    private func stop() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        isRecording = false
    }

    private func handle(_ event: NSEvent) {
        let modifiers = Layout.Modifiers(event.modifierFlags)
        switch Int(event.keyCode) {
        case 53 where modifiers.isEmpty:
            stop()
        case 51 where modifiers.isEmpty:
            shortcut = nil
            stop()
        default:
            guard let new = KeyShortcut(keyCode: Int(event.keyCode), key: event.keyName, modifiers: modifiers) else {
                NSSound.beep()
                return
            }
            shortcut = new
            stop()
        }
    }
}

extension NSEvent {
    /// How macOS names the key in menus.
    fileprivate var keyName: String {
        let names: [UInt16: String] = [
            36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋", 76: "⌅", 117: "⌦",
            115: "↖", 116: "⇞", 119: "↘", 121: "⇟", 123: "←", 124: "→", 125: "↓", 126: "↑",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9",
            109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17",
            79: "F18", 80: "F19", 90: "F20",
        ]
        return names[keyCode] ?? characters(byApplyingModifiers: [])?.uppercased() ?? ""
    }
}
