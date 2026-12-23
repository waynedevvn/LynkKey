import AppKit

/// The shortcut that opens the refine panel (D46): ⌃⇧R, by the key's place on the keyboard.
public enum RefineShortcut {
    static let keyR: UInt16 = 0x0F

    public static func matches(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> Bool {
        keyCode == keyR
            && modifiers.intersection([.command, .control, .option, .shift]) == [.control, .shift]
    }
}

/// Lynk Key's input modes (D2): "….vi" types Vietnamese; "….en" gives every key to the app as a U.S.
/// keyboard does, and exists for the refine panel. Any other ID is Vietnamese (D18).
public enum InputMode {
    public static func passesKeys(_ id: String?) -> Bool { id?.hasSuffix(".en") == true }
}
