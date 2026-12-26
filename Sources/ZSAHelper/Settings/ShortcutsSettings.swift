import SwiftUI
import ZSAHelperCore

/// The shortcuts of Karabiner and macOS, with a search.
struct ShortcutsSettings: View {
    @Bindable var model: ShortcutsModel
    @FocusState private var isSearching: Bool

    var body: some View {
        let karabiner = model.foundInKarabiner
        let mac = model.foundInMac
        VStack(spacing: 0) {
            TextField("Search by name or keys, such as cmd 1", text: $model.search)
                .textFieldStyle(.roundedBorder)
                .controlSize(.large)
                .focused($isSearching)
                .padding([.horizontal, .top], 20)
                .padding(.bottom, 8)
            if karabiner.isEmpty, mac.isEmpty {
                ContentUnavailableView.search(text: model.search).frame(maxHeight: .infinity)
            } else {
                Form {
                    if !karabiner.isEmpty || !model.hasKarabinerShortcuts {
                        Section("Custom (Karabiner)") {
                            ShortcutRows(items: karabiner)
                            if !model.hasKarabinerShortcuts {
                                Text(missing).foregroundStyle(.secondary)
                            }
                        }
                    }
                    if !mac.isEmpty {
                        Section("macOS") { ShortcutRows(items: mac) }
                    }
                }
                .formStyle(.grouped)
            }
        }
        .onAppear { isSearching = true }
        .onChange(of: model.searchRequests) { isSearching = true }
    }

    private var missing: String {
        switch model.karabinerProblem {
        case .notFound: "Karabiner-Elements has no configuration on this Mac."
        case .unreadable: "The configuration of Karabiner-Elements could not be read."
        case nil: "The active profile of Karabiner-Elements has no shortcuts."
        }
    }
}

private struct ShortcutRows: View {
    let items: [ShortcutItem]

    var body: some View {
        ForEach(items, id: \.self) { item in
            LabeledContent(item.name) {
                Text(item.title).foregroundStyle(.primary).fixedSize()
            }
        }
    }
}
