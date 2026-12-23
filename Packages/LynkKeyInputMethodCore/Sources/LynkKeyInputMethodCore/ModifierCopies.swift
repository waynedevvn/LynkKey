import AppKit

/// Tells the modifier changes a client sends again from those of the keyboard, and when a ⌘
/// shortcut the input method saw has reached the app (D11 "Bản sao phím bổ trợ").
///
/// A copy repeats the key and modifiers, sides told apart, of a keyboard change of ⌘, ⇧, ⌥ or ⌃
/// not copied yet. Until the client has sent one, only a copy no keyboard sends counts.
public struct ModifierCopies: Equatable {
    /// What a modifier change is.
    public enum Change: Equatable {
        /// The keyboard changed the modifiers.
        case keyboard
        /// A copy of an earlier keyboard change.
        case copy
        /// The copy of the ⌘ release after the shortcut key `shortcutKey()` waits for.
        case copyAfterShortcut
    }

    private struct KeyboardChange: Equatable {
        var number: UInt64
        var keyCode: UInt16
        var flags: UInt
        var time: TimeInterval
    }

    /// How long typed characters wait for the copy after a shortcut key: longer than a page
    /// busy most of every second takes to return it.
    public static let shortcutWait: TimeInterval = 1.5
    /// A keyboard change older than this is taken to have lost its copy.
    static let copyAge: TimeInterval = 3
    /// How long after the keyboard's last change a change against the keyboard's state shows
    /// that the client sends copies: the keyboard state lags synthetic keys sent a few
    /// milliseconds apart.
    static let provingAge: TimeInterval = 0.15
    static let tracked: NSEvent.ModifierFlags = [.command, .shift, .option, .control]
    /// The modifier each key changes.
    static let keys: [UInt16: NSEvent.ModifierFlags] = [
        0x36: .command, 0x37: .command, 0x38: .shift, 0x3C: .shift,
        0x3A: .option, 0x3D: .option, 0x3B: .control, 0x3E: .control,
    ]
    /// The bits of the raw flags that tell which of the two keys of a modifier is down.
    static let sideBits: UInt = 0x207F

    /// The modifiers held after the keyboard's last change, sides told apart (`state(_:)`).
    private var keyboard: UInt = 0
    /// Keyboard changes whose copy has not come, oldest first.
    private var notCopied: [KeyboardChange] = []
    private var nextNumber: UInt64 = 0
    private var lastKeyboardTime: TimeInterval = -.infinity
    /// The keyboard's latest modifier states, without sides, newest last.
    private var recentStates: [UInt] = [0]
    static let rememberedStates = 4
    /// Changes numbered from here came after the shortcut key waited for.
    private var waitFrom: UInt64?
    /// The client has sent a copy.
    public private(set) var sendsCopies = false
    /// A wait ran out: the client must send the copy of a ⌘ change before keys are held again.
    private var needsCommandCopy = false

    public init() {}

    public var waitsForShortcut: Bool { waitFrom != nil }

    /// The modifiers changed to `flags` by key `keyCode` at `time` (seconds), while the keyboard
    /// holds `held` (HID system state).
    public mutating func changed(
        to flags: NSEvent.ModifierFlags, keyCode: UInt16,
        keyboardHolds held: NSEvent.ModifierFlags, at time: TimeInterval
    ) -> Change {
        guard let modifier = Self.keys[keyCode] else { return .keyboard }
        let state = Self.state(flags)
        notCopied.removeAll { time - $0.time > Self.copyAge }
        // A keyboard state this input method has not seen yet means the change is the keyboard's,
        // handled late; a copy disagrees with a keyboard state already seen.
        let heldTracked = held.intersection(Self.tracked).rawValue
        let heldSeen = recentStates.contains(heldTracked)
        let disagrees =
            heldSeen && flags.intersection(Self.tracked) != held.intersection(Self.tracked)
        let ownDisagrees = heldSeen && flags.contains(modifier) != held.contains(modifier)
        guard
            let index = copiedIndex(
                state: state, keyCode: keyCode, disagrees: disagrees, ownDisagrees: ownDisagrees,
                at: time)
        else {
            noteKeyboardChange(state, keyCode: keyCode, at: time)
            return .keyboard
        }
        let original = notCopied[index]
        notCopied.removeFirst(index + 1)
        sendsCopies = true
        if modifier == .command { needsCommandCopy = false }
        guard let waitFrom, original.number >= waitFrom, !flags.contains(.command) else {
            return .copy
        }
        self.waitFrom = nil
        return .copyAfterShortcut
    }

    /// A ⌘ shortcut key reached the input method. True when keys typed next wait for the copy
    /// of the next ⌘ release, which tells that the app ran the shortcut.
    public mutating func shortcutKey() -> Bool {
        guard sendsCopies, !needsCommandCopy else { return false }
        waitFrom = nextNumber
        return true
    }

    /// The copy did not come in `shortcutWait`.
    public mutating func waitRanOut() {
        waitFrom = nil
        needsCommandCopy = true
    }

    /// The hold ended before the copy came.
    public mutating func stopWaiting() {
        waitFrom = nil
    }

    /// The controller was deactivated: copies still to come belong to the session that ended.
    public mutating func deactivate() {
        notCopied = []
        waitFrom = nil
        keyboard = 0
        recentStates = [0]
    }

    private static func state(_ flags: NSEvent.ModifierFlags) -> UInt {
        flags.intersection(tracked).rawValue | (flags.rawValue & sideBits)
    }

    /// Index in `notCopied` of the keyboard change this change copies, nil for a keyboard change.
    /// `disagrees`: the modifiers are not what the keyboard holds; `ownDisagrees`: the change's own
    /// modifier is not. Before the client has sent a copy, a copy must be one no keyboard sends:
    /// one that keeps the state repeats the keyboard's latest change, and one that changes it
    /// disagrees on its own modifier long enough after the keyboard's latest change that the
    /// keyboard state cannot be lagging.
    private func copiedIndex(
        state: UInt, keyCode: UInt16, disagrees: Bool, ownDisagrees: Bool,
        at time: TimeInterval
    ) -> Int? {
        guard
            let index = notCopied.firstIndex(where: { $0.keyCode == keyCode && $0.flags == state })
        else {
            return nil
        }
        if sendsCopies { return state == keyboard || disagrees ? index : nil }
        if state == keyboard { return notCopied[index].number &+ 1 == nextNumber ? index : nil }
        return ownDisagrees && time - lastKeyboardTime >= Self.provingAge ? index : nil
    }

    private mutating func noteKeyboardChange(_ flags: UInt, keyCode: UInt16, at time: TimeInterval)
    {
        keyboard = flags
        lastKeyboardTime = time
        recentStates.append(flags & Self.tracked.rawValue)
        if recentStates.count > Self.rememberedStates { recentStates.removeFirst() }
        notCopied.append(
            KeyboardChange(number: nextNumber, keyCode: keyCode, flags: flags, time: time))
        nextNumber &+= 1
    }
}
