import AppKit
import Carbon.HIToolbox

/// Gets the selected text of an app that does not tell it, as the user would: ⌘C, with what was in
/// the clipboard put back. Takes the permission `Permission.selection`.
@MainActor
enum CopyKey {
    private static let step = Duration.milliseconds(30)

    /// What was copied after the pasteboard counted `copies`; nil for what a password manager copied.
    static func copied(since copies: Int) -> String? {
        let board = NSPasteboard.general
        guard board.changeCount != copies,
            board.types?.contains(.init("org.nspasteboard.ConcealedType")) != true
        else { return nil }
        return board.string(forType: .string)
    }

    static func selectedText() async -> String? {
        // A password field is in use.
        guard !IsSecureEventInputEnabled() else { return nil }
        // With the keys of the shortcut still down, ⌘C would be another shortcut.
        let held: CGEventFlags = [.maskControl, .maskShift, .maskAlternate, .maskCommand]
        for _ in 0..<30
        where !CGEventSource.flagsState(.combinedSessionState).isDisjoint(with: held) {
            try? await Task.sleep(for: step)
        }
        let board = NSPasteboard.general
        let old = (board.pasteboardItems ?? []).map { item in
            item.types.compactMap { type in item.data(forType: type).map { (type, $0) } }
        }
        let count = board.changeCount
        for isDown in [true, false] {
            let event = CGEvent(
                keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: isDown)
            event?.flags = .maskCommand
            event?.post(tap: .cgSessionEventTap)
        }
        for _ in 0..<20 where board.changeCount == count { try? await Task.sleep(for: step) }
        guard board.changeCount != count else { return nil }
        let text = board.string(forType: .string)
        board.clearContents()
        board.writeObjects(
            old.map { contents in
                let item = NSPasteboardItem()
                for (type, data) in contents { item.setData(data, forType: type) }
                return item
            })
        return text
    }
}
