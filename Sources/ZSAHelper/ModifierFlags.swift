import AppKit
import Carbon.HIToolbox
import ZSAHelperCore

/// The two ways macOS writes modifiers.
extension Layout.Modifiers {
    private struct Flag {
        let modifier: Layout.Modifiers
        let event: NSEvent.ModifierFlags
        let carbon: Int
    }

    private static let flags = [
        Flag(modifier: .control, event: .control, carbon: controlKey),
        Flag(modifier: .option, event: .option, carbon: optionKey),
        Flag(modifier: .shift, event: .shift, carbon: shiftKey),
        Flag(modifier: .command, event: .command, carbon: cmdKey),
    ]

    init(_ eventFlags: NSEvent.ModifierFlags) {
        self = []
        for flag in Self.flags where eventFlags.contains(flag.event) { insert(flag.modifier) }
    }

    var eventFlags: NSEvent.ModifierFlags {
        Self.flags.reduce(into: []) { flags, flag in
            if contains(flag.modifier) { flags.insert(flag.event) }
        }
    }

    var carbonFlags: UInt32 {
        Self.flags.reduce(into: 0) { flags, flag in
            if contains(flag.modifier) { flags |= UInt32(flag.carbon) }
        }
    }
}
