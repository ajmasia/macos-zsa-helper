import AppKit
import SwiftUI
import ZSAHelperCore

/// The sheet that adds or changes an entry of the user.
struct OwnShortcutEditor: View {
    @ViewState var shortcut: OwnShortcut
    let isNew: Bool
    /// The global shortcuts must not act meanwhile.
    let onRecording: (Bool) -> Void
    let onSave: (OwnShortcut) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    TextField("Name", text: $shortcut.name, prompt: Text("What it does"))
                    LabeledContent("Keys") {
                        HStack {
                            TextField("Keys", text: $shortcut.keys, prompt: Text("cmd shift k")).labelsHidden()
                            RecordButton(keys: $shortcut.keys, onRecording: onRecording)
                        }
                    }
                    TextField("Group", text: $shortcut.group, prompt: Text("Optional"))
                } header: {
                    Text(isNew ? "New shortcut" : "Edit shortcut")
                } footer: {
                    Text("""
                        It is only a note: the app does nothing when you press these keys. Write them when another app \
                        takes them before they can be recorded.
                        """)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            EditorButtons(canSave: shortcut.isComplete) { onSave(shortcut) }
        }
        .frame(width: 440, height: 300)
    }
}

/// The sheet that gives another name to a shortcut that was found.
struct ShortcutRenamer: View {
    let row: ShortcutRow
    let onSave: (String) -> Void
    @ViewState private var name: String

    init(row: ShortcutRow, onSave: @escaping (String) -> Void) {
        self.row = row
        self.onSave = onSave
        _name = ViewState(initialValue: row.item.name)
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    TextField("Name", text: $name, prompt: Text(row.foundName ?? ""))
                } header: {
                    Text("Rename \(row.item.title)")
                } footer: {
                    Text("Leave it empty for its own name: \(row.foundName ?? "")").foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            EditorButtons(canSave: true) { onSave(name) }
        }
        .frame(width: 440, height: 210)
    }
}

private struct EditorButtons: View {
    let canSave: Bool
    let save: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack {
            Spacer()
            Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
            Button("Save") {
                save()
                dismiss()
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!canSave)
        }
        .padding([.horizontal, .bottom], 20)
    }
}

/// Writes the next keys pressed. Escape cancels.
private struct RecordButton: View {
    @Binding var keys: String
    let onRecording: (Bool) -> Void
    @ViewState private var monitor: Any?

    var body: some View {
        Button(monitor == nil ? "Record" : "Press the keys…") { monitor == nil ? start() : stop() }
            .onDisappear(perform: stop)
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    private func start() {
        onRecording(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let pressed = event.combination
            if pressed != KeyCombination([], "⎋") { keys = pressed.title }
            stop()
            return nil
        }
    }

    private func stop() {
        guard monitor != nil else { return }
        onRecording(false)
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
    }
}

extension NSEvent {
    fileprivate var combination: KeyCombination {
        var modifiers = KeyCombination.Modifiers()
        if modifierFlags.contains(.control) { modifiers.insert(.control) }
        if modifierFlags.contains(.option) { modifiers.insert(.option) }
        if modifierFlags.contains(.shift) { modifiers.insert(.shift) }
        if modifierFlags.contains(.command) { modifiers.insert(.command) }
        // Arrows and function keys always have it.
        if modifierFlags.contains(.function), !KeyNames.alwaysWithFunction.contains(Int(keyCode)) {
            modifiers.insert(.function)
        }
        return KeyCombination(modifiers, keyName)
    }
}
