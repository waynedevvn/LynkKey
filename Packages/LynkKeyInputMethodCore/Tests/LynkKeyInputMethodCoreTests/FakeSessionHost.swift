import AppKit
import Foundation
import LynkKeyEngine
import LynkKeyShared

@testable import LynkKeyInputMethodCore

/// The controller's side of a `TypingSession` over fake documents: a sender is the
/// `SessionDocument` itself, and a wait runs only when the test says its time is up.
final class FakeSessionHost: TypingSessionHost {
    private(set) var session: TypingSession<FakeSessionHost>!
    /// The document of the session (`IMKInputController.client()`), nil once it is gone.
    var current: SessionDocument?
    private(set) var waits: [(wait: TypingSessionWait, body: () -> Void)] = []
    private(set) var notes: [String] = []
    private(set) var heldTyped: [InPlaceComposer.Outcome] = []
    private(set) var kinds: [PerfLog.Kind] = []

    init(_ text: String = "", underline: Bool = false) {
        let doc = SessionDocument(text)
        current = doc
        session = TypingSession(host: self, options: LynkKeySettings.defaults.engineOptions)
        session.apply(.defaults, underline: underline)
        session.activate()
    }

    func makeClient(_ sender: Any?) -> SessionDocument? { sender as? SessionDocument }
    var sessionSender: Any? { current }
    func after(_ wait: TypingSessionWait, _ body: @escaping () -> Void) {
        waits.append((wait, body))
    }
    func note(_ event: StaticString) { notes.append(event.description) }
    func heldKeysTyped(
        _ outcome: InPlaceComposer.Outcome, into client: SessionDocument, start: UInt64
    ) {
        heldTyped.append(outcome)
    }

    // MARK: - What IMK sends

    /// A key as `LynkKeyInputController.handle` passes it on; the app acts on a key left to it.
    @discardableResult
    func key(_ route: KeyRoute, command: Bool = false) -> Bool {
        let doc = current!
        doc.document.now += 0.2
        let handled = session.reentry.key {
            let result = session.handle(
                route, withCommand: command, time: doc.document.now, client: doc, sender: doc)
            kinds.append(result.kind)
            return result.consumed
        }
        let consumed = handled ?? session.keyWhileBusy(route, sender: doc)
        if !consumed { doc.document.defaultAction(route) }
        return consumed
    }

    /// `⌫` Backspace, `⏎` Return; anything else is a character.
    func type(_ keys: String) {
        for key in keys.unicodeScalars {
            switch key {
            case "⌫": self.key(.backspace)
            case "⏎": self.key(.endWord)
            default: self.key(.character(key))
            }
        }
    }

    func mouseDown() {
        session.reentry.run { [self] in
            _ = session.mouseDown(at: current!.document.now, sender: current)
        }
    }

    func commitComposition() {
        session.reentry.run { [self] in session.commitRequested(sender: current) }
    }

    func deactivateServer() {
        session.reentry.run { [self] in session.deactivate(sender: current) }
    }

    /// ⌘ goes down or up on the keyboard or as a copy the client sends again. `held`: ⌘ is down
    /// on the keyboard.
    @discardableResult
    func command(_ down: Bool, held: Bool, at time: TimeInterval) -> ModifierCopies.Change {
        let change = session.modifiersChanged(
            to: down ? .command : [], keyCode: 0x37, keyboardHolds: held ? .command : [], at: time)
        if change == .copyAfterShortcut {
            session.reentry.run { [self] in session.typeHeldKeys(sender: current) }
        }
        return change
    }

    /// Runs the oldest wait of kind `wait`, as if its time were up.
    func runOut(_ wait: TypingSessionWait) {
        guard let index = waits.firstIndex(where: { $0.wait == wait }) else { return }
        waits.remove(at: index).body()
    }
}

/// A `FakeDocument` for either mode, which can call back into the input method from inside
/// `insertText`.
final class SessionDocument: InPlaceClient, MarkedTextClient {
    let document: FakeDocument
    private(set) var marked = ""
    var onInsert: (() -> Void)?
    var mayBePage = true

    init(_ text: String = "") { document = FakeDocument(text) }

    var text: String { document.text }
    func selectedRange() -> NSRange { document.selectedRange() }
    func text(in range: NSRange) -> String? { document.text(in: range) }
    func insertText(_ text: String, replacementRange: NSRange) {
        marked = ""
        document.insertText(text, replacementRange: replacementRange)
        onInsert?()
    }
    func setMarkedText(_ text: String, selectionRange: NSRange, replacementRange: NSRange) {
        marked = text
    }
    func pause(_ seconds: TimeInterval) { document.pause(seconds) }
    var waitClock: TimeInterval { document.waitClock }
    /// The app selects all its text.
    func selectAll() { document.selectionLength = document.text.utf16.count }
    var insertCount: Int {
        document.calls.filter { if case .insert = $0 { true } else { false } }.count
    }
}
