import Carbon.HIToolbox
import ZSAHelperCore

/// A keyboard shortcut that works in every app. Registering it with macOS needs no permission, unlike
/// listening to the keyboard, and the shortcut does not reach the app in front.
@MainActor
final class GlobalShortcut {
    private static let signature: OSType = 0x5A53_4148 // "ZSAH"

    /// Each one hears the keys of all of them.
    private let id: UInt32
    private let action: @MainActor () -> Void
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init(id: UInt32, action: @escaping @MainActor () -> Void) {
        self.id = id
        self.action = action
    }

    /// Replaces the shortcut, or leaves none. Returns the error if macOS rejects it.
    func register(_ shortcut: KeyShortcut?) -> OSStatus {
        unregister()
        guard let shortcut else { return noErr }
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            var pressed = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &pressed)
            let id = pressed.id
            let shortcut = Unmanaged<GlobalShortcut>.fromOpaque(context).takeUnretainedValue()
            // macOS calls it on the main thread.
            return MainActor.assumeIsolated {
                guard id == shortcut.id else { return OSStatus(eventNotHandledErr) }
                shortcut.action()
                return noErr
            }
        }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else { return status }
        return RegisterEventHotKey(
            UInt32(shortcut.keyCode), shortcut.modifiers.carbonFlags, EventHotKeyID(signature: Self.signature, id: id),
            GetApplicationEventTarget(), 0, &hotKey
        )
    }

    func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
        hotKey = nil
        handler = nil
    }
}
