import ServiceManagement
import SwiftUI
import ZSAHelperCore

struct GeneralSettings: View {
    @Bindable var model: SettingsModel

    var body: some View {
        Form {
            Section("Startup") {
                Toggle("Open at login", isOn: $model.opensAtLogin)
                if model.loginItem == .requiresApproval {
                    LabeledContent("macOS needs your approval") {
                        Button("Open Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                    }
                }
                if let error = model.loginItemError {
                    Text(error).foregroundStyle(.red)
                }
            }
            Section("Overlay") {
                GlobalShortcutRow(
                    title: "Pin shortcut", action: .pin, standard: .pin,
                    shortcut: $model.settings.pinShortcut, model: model
                )
                Toggle("Show it while a layer is active", isOn: $model.settings.showsAutomatically)
                Group {
                    DelayRow(title: "Show after", milliseconds: $model.settings.showDelay)
                    DelayRow(title: "Hide after", milliseconds: $model.settings.hideDelay)
                }
                .disabled(!model.settings.showsAutomatically)
                Toggle("Hide when taking a screenshot", isOn: $model.settings.hidesForScreenshots)
            }
            Section("Shortcuts") {
                GlobalShortcutRow(
                    title: "Open the list", action: .list, standard: .list,
                    shortcut: $model.settings.listShortcut, model: model
                )
            }
            Section {
                Toggle("Bring back the base layer", isOn: $model.settings.bringsBackBaseLayer)
            } header: {
                Text("Keyboard")
            } footer: {
                Text("""
                    Without power, the keyboard forgets its layer and starts on the first one. The app turns it on \
                    again, without saving anything on the keyboard.
                    """)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: model.refreshLoginItem)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshLoginItem()
        }
    }
}

private struct GlobalShortcutRow: View {
    let title: String
    let action: SettingsModel.GlobalAction
    let standard: KeyShortcut
    @Binding var shortcut: KeyShortcut?
    @Bindable var model: SettingsModel

    var body: some View {
        LabeledContent(title) {
            ShortcutRecorder(standard: standard, shortcut: $shortcut, isRecording: Binding(
                get: { model.recordingShortcut == action },
                set: { isRecording in
                    if isRecording {
                        model.recordingShortcut = action
                    } else if model.recordingShortcut == action {
                        model.recordingShortcut = nil
                    }
                }
            ))
        }
        if model.failedShortcuts.contains(action) {
            Text("macOS does not accept this shortcut. It may be in use already.").foregroundStyle(.red)
        }
    }
}

private struct DelayRow: View {
    let title: String
    @Binding var milliseconds: Int

    var body: some View {
        LabeledContent(title) {
            HStack {
                TextField(title, value: $milliseconds, format: .number)
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 56)
                Text("ms")
                Stepper(title, value: $milliseconds, in: Settings.delays, step: 50).labelsHidden()
            }
        }
    }
}

struct LayerSettings: View {
    @Bindable var model: SettingsModel

    var body: some View {
        if let layout = model.layout {
            Form {
                LayerSections(settings: $model.settings, layout: layout)
                PeekSection(model: model, layout: layout)
            }
            .formStyle(.grouped)
        } else {
            ContentUnavailableView(
                "No Layout", systemImage: "keyboard",
                // Without a layout, the first line of the state says why.
                description: Text(model.lines.first ?? "")
            )
        }
    }
}

private struct LayerSections: View {
    @Binding var settings: Settings
    let layout: Layout

    var body: some View {
        Section {
            Picker("Base layer", selection: Binding(
                get: { settings.baseLayer(of: layout) }, set: { settings.setBaseLayer($0, in: layout.id) }
            )) {
                Text("Automatic").tag(Int?.none)
                Divider()
                ForEach(layout.layers, id: \.index) { Text($0.title).tag(Int?.some($0.index)) }
            }
        } header: {
            Text("Layers of \(layout.title)")
        } footer: {
            Text("The overlay hides on the base layer. Automatic follows the layer your keyboard rests on.")
                .foregroundStyle(.secondary)
        }
        Section {
            ForEach(layout.layers, id: \.index) { layer in
                Toggle(isOn: Binding(
                    get: { !settings.isQuiet(layer.index, in: layout.id) },
                    set: { settings.setQuiet(!$0, layer: layer.index, in: layout.id) }
                )) {
                    Text(layer.title)
                    if layout.navigators.contains(where: { $0.autoMouseLayer == layer.index }) {
                        Text("Turned on by the Navigator")
                    }
                }
            }
        } header: {
            Text("Show these layers")
        } footer: {
            Text("The overlay does not show on its own for a layer that is off, and the menu bar names the base one.")
                .foregroundStyle(.secondary)
        }
    }
}

/// The key that shows, for a moment, a layer that does not show on its own.
private struct PeekSection: View {
    @Bindable var model: SettingsModel
    let layout: Layout

    var body: some View {
        Section {
            LabeledContent("Key") { PeekKeyRecorder(model: model, layout: layout) }
            LabeledContent("Hide after") {
                HStack {
                    Text("\(model.settings.peekTime) s").monospacedDigit()
                    Stepper("Hide after", value: $model.settings.peekTime, in: Settings.peekTimes).labelsHidden()
                }
            }
            .disabled(model.settings.peekKey(in: layout.id) == nil)
        } header: {
            Text("Show a hidden layer for a moment")
        } footer: {
            Text("""
                Press the key while the layer is active. The key still does its own action: one set to None in Oryx \
                does nothing else, and does not end the layer of the Navigator.
                """)
                .foregroundStyle(.secondary)
        }
    }
}

struct AppearanceSettings: View {
    @Bindable var model: SettingsModel

    var body: some View {
        Form {
            Section {
                PercentRow(title: "Opacity", value: $model.settings.opacity, range: Settings.opacities)
                PercentRow(title: "Size", value: $model.settings.scale, range: Settings.scales)
                Toggle("Show keys only", isOn: $model.settings.showsKeysOnly)
                Toggle("Light up pressed keys", isOn: $model.settings.lightsUpPressedKeys)
            } header: {
                Text("Overlay")
            } footer: {
                Text("""
                    The overlay stays on screen while you change it, and never grows beyond the screen. Pressed keys \
                    do not light up in password fields.
                    """)
                    .foregroundStyle(.secondary)
            }
            PositionSection(model: model)
            Section {
                Picker("Show", selection: $model.settings.menuBarStyle) {
                    Text("Icon").tag(Settings.MenuBarStyle.icon)
                    Text("Active layer").tag(Settings.MenuBarStyle.layer)
                    Text("Icon and active layer").tag(Settings.MenuBarStyle.iconAndLayer)
                }
            } header: {
                Text("Menu bar")
            } footer: {
                if model.settings.menuBarStyle != .icon {
                    Text("Hold ⌘ and drag it to the left end of the menu bar so that it does not move other icons.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct PositionSection: View {
    @Bindable var model: SettingsModel

    var body: some View {
        Section {
            Picker("Position", selection: $model.settings.position) {
                ForEach(OverlayPosition.Preset.allCases, id: \.self) { preset in
                    Text(preset.title).tag(OverlayPosition.preset(preset))
                }
                if case .dragged = model.settings.position {
                    Divider()
                    Text("Custom").tag(model.settings.position)
                }
            }
            Picker("Screen", selection: $model.chosenScreenID) {
                Text("The one in use").tag(String?.none)
                Divider()
                ForEach(model.screens, id: \.id) { Text($0.name).tag(String?.some($0.id)) }
                if let screen = model.unpluggedScreen {
                    Text("\(screen.name) (not connected)").tag(String?.some(screen.id))
                }
            }
            Toggle("Move by dragging", isOn: $model.settings.movesByDragging)
            LabeledContent("Reset position") {
                Button("Reset") { model.settings.resetPosition() }.disabled(model.settings.hasDefaultPosition)
            }
        } header: {
            Text("Position")
        } footer: {
            Text("""
                While it can be dragged, also to another screen, the overlay takes clicks instead of letting them \
                through. If its screen is not connected, it shows on the main one.
                """)
                .foregroundStyle(.secondary)
        }
        .onAppear(perform: model.refreshScreens)
        .onReceive(NotificationCenter.default.publisher(
            for: NSApplication.didChangeScreenParametersNotification
        )) { _ in model.refreshScreens() }
    }
}

private struct PercentRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        LabeledContent(title) {
            HStack {
                Slider(value: $value, in: range) { Text(title) }.labelsHidden().frame(width: 200)
                Text(value, format: .percent.precision(.fractionLength(0)))
                    .monospacedDigit()
                    .frame(width: 44, alignment: .trailing)
            }
        }
    }
}

struct StatusSettings: View {
    let model: SettingsModel
    private let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String

    var body: some View {
        Form {
            ForEach(model.details, id: \.title) { detail in
                LabeledContent(detail.title) { Text(detail.value).textSelection(.enabled) }
            }
            if let version {
                Section { LabeledContent("ZSA Helper version") { Text(version).textSelection(.enabled) } }
            }
        }
        .formStyle(.grouped)
    }
}
