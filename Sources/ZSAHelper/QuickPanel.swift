import SwiftUI
import ZSAHelperCore

/// What is needed every day, one click away from the menu bar.
struct QuickPanel: View {
    @Bindable var model: SettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            Divider()
            SwitchRow(title: "Pin overlay", detail: model.settings.pinShortcut?.title, isOn: Binding(
                get: { model.isPinned }, set: { _ in model.actions.togglePin() }
            ))
            SwitchRow(title: "Show while a layer is active", isOn: $model.settings.showsAutomatically)
            SliderRow(title: "Opacity", value: $model.settings.opacity, range: Settings.opacities, preview: preview)
            SliderRow(title: "Size", value: $model.settings.scale, range: Settings.scales, preview: preview)
            Divider()
            footer
        }
        .padding(16)
        .frame(width: 270)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("ZSA Helper").font(.headline)
                Spacer()
                Circle().fill(model.isConnected ? .green : .orange).frame(width: 7, height: 7)
                Text(model.isConnected ? "Connected" : "Not connected").font(.subheadline)
            }
            ForEach(Array(model.lines.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Like the items of a menu, whose shortcuts work while the panel is open.
    private var footer: some View {
        VStack(spacing: 4) {
            ActionRow(title: "Preferences…", key: ",") { model.actions.openSettings() }
            ActionRow(title: "Refresh Layout", key: "r") { model.actions.refreshLayout() }
                .disabled(!model.canRefresh)
            Divider().padding(.vertical, 4)
            ActionRow(title: "Quit ZSA Helper", key: "q") { NSApp.terminate(nil) }
        }
    }

    private func preview(_ isChanging: Bool) {
        model.actions.preview(isChanging, .menuBarPanel)
    }
}

private struct SwitchRow: View {
    let title: String
    var detail: String?
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            if let detail { Text(detail).foregroundStyle(.secondary) }
            Toggle(title, isOn: $isOn)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
    }
}

private struct ActionRow: View {
    private static let inset: CGFloat = 8

    let title: String
    /// Pressed with Command.
    let key: Character
    let action: () -> Void
    @ViewState private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                Text("⌘\(key.uppercased())").foregroundStyle(.secondary)
            }
            .padding(.horizontal, Self.inset)
            .padding(.vertical, 4)
            .background(.primary.opacity(isHovered && isEnabled ? 0.1 : 0), in: .rect(cornerRadius: 5))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(KeyEquivalent(key))
        .onHover { isHovered = $0 }
        // The text lines up with the rest of the panel.
        .padding(.horizontal, -Self.inset)
    }
}

private struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let preview: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(value, format: .percent.precision(.fractionLength(0)))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Slider(value: $value, in: range) { Text(title) } onEditingChanged: { preview($0) }
                .labelsHidden()
                .controlSize(.small)
        }
        .font(.subheadline)
    }
}
