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

    private var footer: some View {
        HStack {
            Button("All Settings…") { model.actions.openSettings() }
                .foregroundStyle(.tint)
            Spacer()
            Button("Refresh Layout", systemImage: "arrow.clockwise") { model.actions.refreshLayout() }
                .labelStyle(.iconOnly)
                .disabled(!model.canRefresh)
                .help("Refresh Layout")
            Button("Quit ZSA Helper", systemImage: "power") { NSApp.terminate(nil) }
                .labelStyle(.iconOnly)
                .help("Quit ZSA Helper")
        }
        .buttonStyle(.borderless)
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
