import AppKit
import Carbon

/// What the controller does with one key-down event, decided from the event fields only.
public enum KeyRoute: Equatable, Sendable {
    /// Reset the engine and let the app handle the key: ⌘/⌃/⌥ shortcuts, Esc, function
    /// keys, dead keys, multi-character events (D4, D18).
    case ignore
    /// As `ignore`, for a key that moves the caret or the selection: arrows, Home, End,
    /// Page Up, Page Down, with any modifier. The next key may wait for the app to apply
    /// it (N3 "Ngoại lệ sau phím di chuyển chưa áp").
    case move
    /// As `move`, for ← (-1) or → (+1) with no ⇧, ⌘, ⌃ or ⌥: with nothing selected the caret
    /// moves one character, so a run of these keys has a known end (N3 "Ngoại lệ sau phím di
    /// chuyển chưa áp").
    case step(Int)
    /// Delete key: `VietEngine.backspace()` (D32). 0x7F is never fed to `handle`.
    case backspace
    /// Return, Tab, keypad Enter: `VietEngine.endWord()`, then the app handles the key
    /// itself (a chat app must still send the message on Return).
    case endWord
    /// A character produced by the keyboard layout: `VietEngine.handle(_:)`.
    case character(Unicode.Scalar)

    /// The key moves the caret or the selection (`move`, `step`).
    public var movesCaret: Bool {
        switch self {
        case .move, .step: true
        default: false
        }
    }
}

public enum KeyRouter {
    // Virtual key codes (HIToolbox/Events.h, layout independent).
    static let keyReturn: UInt16 = 0x24
    public static let keyTab: UInt16 = 0x30
    static let keyDelete: UInt16 = 0x33
    public static let keyEscape: UInt16 = 0x35
    static let keyKeypadEnter: UInt16 = 0x4C
    static let keyForwardDelete: UInt16 = 0x75
    static let keyHome: UInt16 = 0x73
    static let keyEnd: UInt16 = 0x77
    static let keyPageUp: UInt16 = 0x74
    static let keyPageDown: UInt16 = 0x79
    static let keyLeft: UInt16 = 0x7B
    static let keyRight: UInt16 = 0x7C
    static let keyDown: UInt16 = 0x7D
    static let keyUp: UInt16 = 0x7E

    /// ←, ↑, Home or Page Up.
    public static func movesBackward(_ keyCode: UInt16) -> Bool {
        [keyLeft, keyUp, keyHome, keyPageUp].contains(keyCode)
    }

    /// Return or keypad Enter with no shortcut modifier.
    public static func isReturn(_ keyCode: UInt16, _ route: KeyRoute) -> Bool {
        route == .endWord && (keyCode == keyReturn || keyCode == keyKeypadEnter)
    }

    /// Modifiers that turn a key into a shortcut or an alternate character: reset only (D4).
    static let shortcutModifiers: NSEvent.ModifierFlags = [.command, .control, .option]

    /// - Parameters:
    ///   - characters: `NSEvent.characters`, read only for key-down events (it throws for
    ///     other event types). nil or empty for dead keys.
    public static func route(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, characters: String?)
        -> KeyRoute
    {
        let selectsOrJumps: NSEvent.ModifierFlags = shortcutModifiers.union(.shift)
        switch keyCode {
        case keyLeft, keyRight:
            guard modifiers.intersection(selectsOrJumps).isEmpty else { return .move }
            return .step(keyCode == keyLeft ? -1 : 1)
        case keyHome, keyEnd, keyPageUp, keyPageDown, keyDown, keyUp:
            return .move
        default:
            break
        }
        if !modifiers.intersection(shortcutModifiers).isEmpty { return .ignore }
        switch keyCode {
        case keyDelete:
            return .backspace
        case keyReturn, keyTab, keyKeypadEnter:
            return .endWord
        case keyEscape, keyForwardDelete:
            return .ignore
        default:
            break
        }
        // A dead key (no or empty `characters`) and an event of several characters go to
        // the app (N3).
        guard let characters else { return .ignore }
        var scalars = characters.unicodeScalars.makeIterator()
        guard let scalar = scalars.next(), scalars.next() == nil else { return .ignore }
        if isControlOrFunctionKey(scalar) { return .ignore }
        return .character(scalar)
    }

    /// A control character, or the private-use range AppKit uses for function keys
    /// (`NSUpArrowFunctionKey`…); `route` resets on it, so neither the engine nor the cursor
    /// tracker takes it as typed text.
    static func isControlOrFunctionKey(_ scalar: Unicode.Scalar) -> Bool {
        let v = scalar.value
        return v < 0x20 || v == 0x7F || (v >= 0xF700 && v <= 0xF8FF)
    }
}

/// Runs everything that touches a controller's typing state (keys, resets, commits,
/// settings reloads) one at a time, never one inside another (D18).
///
/// The controller lends its engine and composers `inout` to each body, and the client calls
/// made inside are synchronous. A call back into the controller during one
/// (`commitComposition`, `deactivateServer`, a notification from a nested run loop) would
/// touch them while borrowed and trap on Swift's exclusivity check. So a call that arrives
/// while busy runs right after the current body, in arrival order, and a key that arrives
/// while busy is not handled (`key` returns nil).
///
/// A class, so that the bodies run while none of its own properties is borrowed.
public final class KeyReentry {
    /// A body (key, reset, reload) is running.
    private(set) var isBusy = false
    public var isIdle: Bool { !isBusy }
    private var deferred: [() -> Void] = []

    public init() {}

    /// Runs `body` now, or after the body that is running when busy.
    public func run(_ body: @escaping () -> Void) {
        guard !isBusy else {
            deferred.append(body)
            return
        }
        isBusy = true
        body()
        drain()
        isBusy = false
    }

    /// Handles a key with `body` and returns its result; nil when busy, and the caller then
    /// lets the key go to the app untouched.
    public func key(_ body: () -> Bool) -> Bool? {
        guard !isBusy else { return nil }
        isBusy = true
        let result = body()
        drain()
        isBusy = false
        return result
    }

    /// Runs the calls kept while busy, oldest first, including those they keep in turn.
    private func drain() {
        while !deferred.isEmpty {
            let next = deferred.removeFirst()
            next()
        }
    }
}

/// Whether a `kTISNotifySelectedKeyboardInputSourceChanged` notification ends the word
/// (D18; reset without restore, D4).
///
/// Any process can post this distributed notification, and it does not say what changed,
/// so the controller compares the current source with the one it saw last
/// (`LynkKeyInputController.inputSourceDidChange`): only a real switch ends the word. A switch
/// away and back that IMK does not report posts two notifications, and the first one finds
/// the other source current.
public enum InputSourceChange {
    /// - Parameters:
    ///   - previous: the source ID seen last, nil if unknown.
    ///   - current: the source ID now, nil if it could not be read.
    ///   - ownBundleID: this input method's bundle ID; its input modes are
    ///     `<bundle ID>.<mode>` (D24).
    /// - Returns: true when the current source is unknown, not Lynk Key, or not the one seen last.
    public static func endsWord(previous: String?, current: String?, ownBundleID: String?) -> Bool {
        guard let current, let ownBundleID, isOwn(current, bundleID: ownBundleID) else {
            return true
        }
        guard let previous else { return true }
        return previous != current
    }

    /// `sourceID` is this input method or one of its modes (`….LynkKey.vi`, D24).
    static func isOwn(_ sourceID: String, bundleID: String) -> Bool {
        !bundleID.isEmpty && (sourceID == bundleID || sourceID.hasPrefix(bundleID + "."))
    }

    /// The ID of the selected keyboard input source (for Lynk Key, its input mode), or nil.
    /// One TIS read, at activation and at a change notification, never per key (N3).
    public static func currentSourceID() -> String? {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
            let pointer = TISGetInputSourceProperty(source, kTISPropertyInputSourceID)
        else { return nil }
        let id = Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
        return id.isEmpty ? nil : id
    }
}
