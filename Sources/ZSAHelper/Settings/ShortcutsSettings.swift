import SwiftUI
import ZSAHelperCore

/// The shortcuts of the user, of Karabiner and of macOS, with a search.
struct ShortcutsSettings: View {
    private enum Editing: Identifiable {
        case new
        case own(OwnShortcut)
        case name(ShortcutRow)

        var id: String {
            switch self {
            case .new: "new"
            case .own(let shortcut): shortcut.id.uuidString
            case .name(let row): row.id
            }
        }
    }

    @Bindable var model: ShortcutsModel
    let keyboard: SettingsModel
    @FocusState private var isSearching: Bool
    @ViewState private var editing: Editing?

    var body: some View {
        VStack(spacing: 0) {
            bar
            list
        }
        .onAppear { isSearching = true }
        .onChange(of: model.searchRequests) { isSearching = true }
        .sheet(item: $editing) { editing in
            switch editing {
            case .new: editor(of: OwnShortcut(), isNew: true)
            case .own(let shortcut): editor(of: shortcut, isNew: false)
            case .name(let row): ShortcutRenamer(row: row) { model.edits.rename(row, to: $0) }
            }
        }
    }

    private func editor(of shortcut: OwnShortcut, isNew: Bool) -> some View {
        OwnShortcutEditor(shortcut: shortcut, isNew: isNew, onRecording: { model.onRecording?($0) }, onSave: {
            model.edits.save($0)
        })
    }

    private var bar: some View {
        HStack {
            TextField("Search by name or keys, such as cmd 1", text: $model.search)
                .textFieldStyle(.roundedBorder)
                .focused($isSearching)
            if model.hiddenCount > 0 {
                Toggle("Show Hidden", systemImage: model.showsHidden ? "eye" : "eye.slash", isOn: $model.showsHidden)
                    .toggleStyle(.button)
                    .labelStyle(.iconOnly)
                    .help("Show the \(model.hiddenCount) hidden")
            }
            Button("Add Shortcut", systemImage: "plus") { editing = .new }
                .labelStyle(.iconOnly)
                .help("Add a shortcut of your own")
        }
        .controlSize(.large)
        .padding([.horizontal, .top], 20)
        .padding(.bottom, 8)
    }

    @ViewBuilder private var list: some View {
        let own = model.ownRows
        let karabiner = model.karabinerRows
        let mac = model.macRows
        if own.isEmpty, karabiner.isEmpty, mac.isEmpty, !model.search.isEmpty {
            ContentUnavailableView.search(text: model.search).frame(maxHeight: .infinity)
        } else {
            Form {
                ForEach(own, id: \.group) { group, rows in
                    Section(group.isEmpty ? "Mine" : "Mine: \(group)") { lines(rows) }
                }
                if !karabiner.isEmpty || !model.hasKarabinerShortcuts {
                    Section("Custom (Karabiner)") {
                        lines(karabiner)
                        if !model.hasKarabinerShortcuts {
                            Text(missing).foregroundStyle(.secondary)
                        }
                    }
                }
                if !mac.isEmpty {
                    Section("macOS") { lines(mac) }
                }
            }
            .formStyle(.grouped)
        }
    }

    private func lines(_ rows: [ShortcutRow]) -> some View {
        ForEach(rows) { row in
            LabeledContent {
                HStack {
                    Text(row.item.title).foregroundStyle(.primary).fixedSize()
                    Menu("Change", systemImage: "ellipsis.circle") { actions(for: row) }
                        .labelStyle(.iconOnly)
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                }
            } label: {
                Text(row.item.name)
                if let route = route(of: row) { Text(route) }
            }
            .opacity(row.isHidden ? 0.5 : 1)
            .contextMenu { actions(for: row) }
        }
    }

    private func route(of row: ShortcutRow) -> String? {
        // Karabiner tells one side from the other.
        keyboard.routes.flatMap { row.item.route(with: $0, anySide: !row.isFromKarabiner) }
    }

    @ViewBuilder private func actions(for row: ShortcutRow) -> some View {
        if let own = row.own {
            Button("Edit…") { editing = .own(own) }
            Button("Delete", role: .destructive) { model.edits.delete(own) }
        } else {
            Button("Rename…") { editing = .name(row) }
            if row.isRenamed {
                Button("Restore Its Name") { model.edits.rename(row, to: "") }
            }
            Button(row.isHidden ? "Show" : "Hide") { model.edits.setHidden(!row.isHidden, row) }
        }
    }

    private var missing: String {
        switch model.karabinerProblem {
        case .notFound: "Karabiner-Elements has no configuration on this Mac."
        case .unreadable: "The configuration of Karabiner-Elements could not be read."
        case nil: "The active profile of Karabiner-Elements has no shortcuts."
        }
    }
}
