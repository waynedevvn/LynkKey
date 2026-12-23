import Carbon.HIToolbox
import LynkKeyShared

/// ⌃⇧S anywhere: the user draws an area of the screen to translate (D47). macOS gives a shortcut to
/// the app that registered it without letting it see any other key.
@MainActor
enum ScreenShortcut {
    private static var registered: EventHotKeyRef?

    static func register() {
        guard registered == nil else { return }
        var pressed = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, _ in
                MainActor.assumeIsolated { RefineLink.ask(.readScreen) }
                return noErr
            }, 1, &pressed, nil, nil)
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_S), UInt32(controlKey | shiftKey),
            EventHotKeyID(signature: 0x4C59_4E4B, id: 1), GetApplicationEventTarget(), 0,
            &registered)
        if status != noErr { settingsLogger.error("event=screen-shortcut status=\(status)") }
    }
}
