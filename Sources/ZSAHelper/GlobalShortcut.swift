import Carbon.HIToolbox

/// A keyboard shortcut that works in every app. Registering it with macOS needs no permission, unlike
/// listening to the keyboard, and the shortcut does not reach the app in front.
@MainActor
final class GlobalShortcut {
    private static let signature: OSType = 0x5A53_4148 // "ZSAH"

    private let action: @MainActor () -> Void
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init(action: @escaping @MainActor () -> Void) {
        self.action = action
    }

    /// Returns the error if macOS rejects the shortcut, for example because another app has it.
    func register(keyCode: Int, modifiers: Int) -> OSStatus {
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            let shortcut = Unmanaged<GlobalShortcut>.fromOpaque(context).takeUnretainedValue()
            // macOS calls it on the main thread.
            MainActor.assumeIsolated { shortcut.action() }
            return noErr
        }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else { return status }
        return RegisterEventHotKey(
            UInt32(keyCode), UInt32(modifiers), EventHotKeyID(signature: Self.signature, id: 1),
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
