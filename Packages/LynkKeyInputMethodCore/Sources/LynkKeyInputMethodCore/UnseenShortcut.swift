import AppKit

/// Tells when a ⌘ shortcut went to the app without reaching the input method (D11 "Sau phím
/// tắt"). An AppKit app runs a menu key equivalent (⌘A, ⌘Z in TextEdit) before the input
/// method sees the key; the input method sees only ⌘ go down and up (`flagsChanged`).
///
/// Only a key or click that carries ⌘ tells that the shortcut reached the input method; a key
/// without ⌘ says nothing about it.
public struct UnseenShortcut: Equatable {
    private var commandDown = false
    private var commandEventSeen = false

    public init() {}

    /// The modifiers changed to `flags`. True when ⌘ went up with no key or click carrying ⌘
    /// reaching the input method since ⌘ last went up: the app may have run a shortcut.
    public mutating func modifiersChanged(_ flags: NSEvent.ModifierFlags) -> Bool {
        let down = flags.contains(.command)
        defer { commandDown = down }
        guard !down, commandDown else { return false }
        defer { commandEventSeen = false }
        return !commandEventSeen
    }

    /// A key or a click with `modifiers` reached the input method, which handles it itself.
    public mutating func noteEvent(modifiers: NSEvent.ModifierFlags) {
        if modifiers.contains(.command) { commandEventSeen = true }
    }

    /// The controller was activated or deactivated: a ⌘ held across it belongs to another app.
    public mutating func reset() {
        self = UnseenShortcut()
    }
}
