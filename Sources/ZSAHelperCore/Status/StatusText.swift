/// The status lines shown in the menu.
public enum StatusText {
    public static func lines(for status: KeyboardStatus, layout: CurrentLayout.State = .none) -> [String] {
        switch status.link {
        case .stopped:
            ["Not running"]
        case .searching:
            ["Looking for your ZSA keyboard…"]
        case .unsupported(let name):
            ["\(name) is not supported, only the Voyager is"]
        case .unavailable(let name, .notPermitted):
            ["macOS does not allow reading the \(name)"]
        case .unavailable(_, .inUse):
            ["Keymapp is using the keyboard. Close it to continue"]
        case .unavailable(let name, .failed):
            ["Cannot connect to the \(name), trying again…"]
        case .connected(let name):
            ["\(name) connected"] + firmwareLines(for: status, layout: layout)
        }
    }

    /// Everything that is known, for the settings window.
    public static func details(
        for status: KeyboardStatus, layout state: CurrentLayout.State, base: Int?
    ) -> [Detail] {
        guard case .connected(let name) = status.link else {
            return [Detail("Keyboard", lines(for: status)[0])]
        }
        var details = [Detail("Keyboard", "\(name) connected"), Detail("Firmware", firmware(status))]
        guard case .oryx = status.firmware else { return details }

        details.append(Detail("Layout", state.layout?.title ?? layoutLines(state)?.first ?? "Unknown"))
        if case .loaded(let loaded) = state {
            details.append(Detail("Loaded from", source(loaded)))
        }
        details.append(Detail("Active layer", layerName(status.layer, in: state.layout)))
        guard let layout = state.layout else { return details }
        if let base { details.append(Detail("Base layer", layerName(base, in: layout))) }
        details.append(Detail("Navigator", navigators(of: layout)))
        return details
    }

    public struct Detail: Equatable, Sendable {
        public let title: String
        public let value: String

        init(_ title: String, _ value: String) {
            self.title = title
            self.value = value
        }
    }

    private static func firmware(_ status: KeyboardStatus) -> String {
        let name = switch status.firmware {
        case nil: "Reading…"
        case .oryx(let layout, let revision): "\(layout), revision \(revision)"
        case .other(let id): "\(id), not an Oryx layout"
        case .silent: "Not an Oryx layout"
        }
        return status.protocolVersion.map { "\(name) (protocol \($0))" } ?? name
    }

    private static func source(_ loaded: LoadedLayout) -> String {
        switch loaded.source {
        case .cache: "Saved copy"
        case .oryx: "Oryx"
        case .keymapp: "Keymapp"
        case .olderRevision: "Saved copy of an older revision, \(loaded.layout.id.revision)"
        }
    }

    private static func navigators(of layout: Layout) -> String {
        let modules = layout.navigators.map { navigator in
            let kind = navigator.kind == .unknown ? "module" : navigator.kind.rawValue
            let module = "\(navigator.side.rawValue.capitalized) \(kind)"
            guard let layer = navigator.autoMouseLayer else { return module }
            return "\(module), turns on \(layerName(layer, in: layout))"
        }
        return modules.isEmpty ? "None" : modules.joined(separator: "; ")
    }

    /// Why there is no layer to draw, or nil if there is one.
    static func problem(_ status: KeyboardStatus, layout: CurrentLayout.State) -> String? {
        let lines = lines(for: status, layout: layout)
        guard case .connected = status.link else { return lines.first }
        guard case .oryx = status.firmware, layout.layout != nil else { return lines.dropFirst().first }
        return nil
    }

    private static func firmwareLines(for status: KeyboardStatus, layout: CurrentLayout.State) -> [String] {
        switch status.firmware {
        case nil:
            return ["Reading the firmware…"]
        case .other, .silent:
            return ["This firmware is not an Oryx layout"]
        case .oryx(let layoutID, let revisionID):
            var lines = layoutLines(layout) ?? ["Layout \(layoutID), revision \(revisionID)"]
            lines.append("Active layer: \(layerName(status.layer, in: layout.layout))")
            if let version = status.protocolVersion, !OryxCommand.supportedProtocolVersions.contains(version) {
                lines.append("Protocol version \(version) has not been tested")
            }
            return lines
        }
    }

    private static func layoutLines(_ state: CurrentLayout.State) -> [String]? {
        switch state {
        case .none:
            return nil
        case .loading(let id):
            return ["Loading layout \(id.layout)…"]
        case .unavailable(let id, .noLayout):
            return ["Oryx did not return layout \(id.layout)"]
        case .unavailable(let id, .unreachable):
            return ["Layout \(id.layout) is not available, check the network"]
        case .loaded(let loaded):
            let title = "\(loaded.layout.title), revision \(loaded.layout.id.revision)"
            if loaded.source == .olderRevision {
                return [title, "Out of date: revision \(loaded.requested.revision) could not be loaded"]
            }
            return switch loaded.refreshProblem {
            case nil: [title]
            case .unreachable: [title, "Could not reach Oryx, showing the saved layout"]
            case .noLayout: [title, "Oryx did not return the layout, showing the saved one"]
            }
        }
    }

    private static func layerName(_ index: Int?, in layout: Layout?) -> String {
        guard let index else { return "unknown until it changes" }
        return layout?.layer(index)?.title ?? String(index)
    }
}
