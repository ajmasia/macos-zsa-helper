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
