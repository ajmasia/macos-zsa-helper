import AppKit
import SwiftUI
import ZSAHelperCore

/// Shows where the chosen key is, and takes the next one pressed on the keyboard.
struct PeekKeyRecorder: View {
    @Bindable var model: SettingsModel
    let layout: Layout
    @ViewState private var monitor: Any?
    /// When the key was chosen.
    @ViewState private var chosenAt: Date?

    var body: some View {
        HStack(spacing: 10) {
            if let key, !model.isRecordingPeekKey {
                KeyMap(key: key)
                    .help(VoyagerGeometry.name(ofKey: key))
                    .accessibilityElement()
                    .accessibilityLabel(VoyagerGeometry.name(ofKey: key))
            }
            Button(title) { model.isRecordingPeekKey.toggle() }
                .disabled(!model.isConnected)
            if key != nil, !model.isRecordingPeekKey {
                Button("Remove Key", systemImage: "xmark.circle.fill") { model.settings.setPeekKey(nil, in: layout.id) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Remove the key")
            }
        }
        .onChange(of: model.isRecordingPeekKey) { _, isRecording in
            if isRecording { ignoreTyping() } else { chosenAt = .now }
        }
        .onDisappear(perform: stop)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    private var key: Int? { model.settings.peekKey(in: layout.id) }

    private var title: String {
        if model.isRecordingPeekKey { return "Press a key on the Voyager…" }
        return key == nil ? "Choose…" : "Change…"
    }

    private func stop() {
        model.isRecordingPeekKey = false
        allowTyping()
    }

    /// The chosen key also types: it must not press a button or close the window. The keyboard may report
    /// it to the app before macOS types it, and it repeats while it is held.
    private func ignoreTyping() {
        allowTyping()
        chosenAt = nil
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let chosenAt, chosenAt.timeIntervalSinceNow < -0.5, !event.isARepeat else { return nil }
            allowTyping()
            return event
        }
    }

    private func allowTyping() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
    }
}

/// The shape of the keyboard with one key lit up.
private struct KeyMap: View {
    private static let unit = 7.0

    let key: Int

    var body: some View {
        Canvas { context, _ in
            for (index, place) in VoyagerGeometry.keys.enumerated() {
                let frame = CGRect(
                    x: place.x * Self.unit, y: place.y * Self.unit, width: Self.unit - 1.5, height: Self.unit - 1.5
                )
                context.fill(
                    Path(roundedRect: frame, cornerRadius: 1.5),
                    with: index == key ? .color(.accentColor) : .color(.primary.opacity(0.2))
                )
            }
        }
        .frame(width: VoyagerGeometry.width * Self.unit, height: VoyagerGeometry.height * Self.unit)
    }
}
