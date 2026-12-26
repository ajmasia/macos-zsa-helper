import AppKit
import SwiftUI
import ZSAHelperCore

/// A button that takes the next shortcut typed. Escape cancels and Delete leaves none.
struct ShortcutRecorder: View {
    let standard: KeyShortcut
    @Binding var shortcut: KeyShortcut?
    @Binding var isRecording: Bool
    @ViewState private var monitor: Any?

    var body: some View {
        HStack {
            Button(title) { isRecording ? stop() : start() }
                .monospacedDigit()
            if shortcut != standard, !isRecording {
                Button("Restore Default", systemImage: "arrow.uturn.backward") { shortcut = standard }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Restore \(standard.title)")
            }
        }
        // Another recorder may have taken its place.
        .onChange(of: isRecording) { if !isRecording { stopListening() } }
        .onDisappear(perform: stop)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    private var title: String {
        if isRecording { return "Type a shortcut…" }
        return shortcut?.title ?? "None"
    }

    private func start() {
        stopListening()
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    private func stop() {
        stopListening()
        isRecording = false
    }

    private func stopListening() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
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
        KeyNames.special[Int(keyCode)] ?? characters(byApplyingModifiers: [])?.uppercased() ?? ""
    }
}
