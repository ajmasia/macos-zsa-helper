/// The status lines shown in the menu.
public enum StatusText {
    public static func lines(for status: KeyboardStatus) -> [String] {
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
            ["\(name) connected"] + firmwareLines(for: status)
        }
    }

    private static func firmwareLines(for status: KeyboardStatus) -> [String] {
        switch status.firmware {
        case nil:
            return ["Reading the firmware…"]
        case .other, .silent:
            return ["This firmware is not an Oryx layout"]
        case .oryx(let layoutID, let revisionID):
            let layer = status.layer.map(String.init) ?? "unknown until it changes"
            var lines = ["Layout \(layoutID), revision \(revisionID)", "Active layer: \(layer)"]
            if let version = status.protocolVersion, !OryxCommand.supportedProtocolVersions.contains(version) {
                lines.append("Protocol version \(version) has not been tested")
            }
            return lines
        }
    }
}
