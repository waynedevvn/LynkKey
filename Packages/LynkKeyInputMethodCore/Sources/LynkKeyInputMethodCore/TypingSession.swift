import AppKit
import LynkKeyEngine
import LynkKeyShared

/// What a typing session needs from the controller that owns it: `LynkKeyInputController` in the
/// input method, a fake with a hand-run clock in the unit tests.
public protocol TypingSessionHost: AnyObject {
    associatedtype Client: InPlaceClient & MarkedTextClient

    /// The client of an IMK `sender`, nil when the sender takes no text (D18).
    func makeClient(_ sender: Any?) -> Client?
    /// The sender of the session itself (`IMKInputController.client()`), nil once it is gone.
    var sessionSender: Any? { get }
    /// Runs `body` on the main thread after `wait.seconds`, unless the host is gone by then.
    func after(_ wait: TypingSessionWait, _ body: @escaping () -> Void)
    /// `PerfLog.note` with the client's app.
    func note(_ event: StaticString)
    /// The held characters went into `client` as `outcome` says; `start`: `PerfLog.now()` before.
    func heldKeysTyped(_ outcome: InPlaceComposer.Outcome, into client: Client, start: UInt64)
}

/// The waits a session asks its host for.
public enum TypingSessionWait: Equatable, Sendable {
    /// A commit request waits for the `deactivateServer` of a focus or source change.
    case commitSettle
    /// Held characters wait for the app to run a ⌘ shortcut.
    case shortcut
    /// The terminal is done with the key (`TerminalComposer.flush`).
    case terminalKey

    public var seconds: TimeInterval {
        switch self {
        case .commitSettle: InPlaceComposer.commitSettle
        case .shortcut: ModifierCopies.shortcutWait
        case .terminalKey: 0
        }
    }
}

/// The typing state of one client session and the order in which keys, resets, commit requests
/// and expired waits act on it. It knows no InputMethodKit type: a `sender` goes back to the host.
///
/// Everything but `modifiersChanged` and `keyWhileBusy` runs inside `reentry` (D18).
public final class TypingSession<Host: TypingSessionHost> {
    /// Owns this session, and keeps itself alive while it calls it.
    private unowned let host: Host
    public let reentry = KeyReentry()
    private(set) var engine: VietEngine
    /// In-place mode (D11, D20).
    private(set) var inPlace = InPlaceComposer()
    /// Underline mode (D13).
    private(set) var composer = MarkedComposer()
    /// Words are typed as marked text: the app's rule says so, or the page hides its text.
    public var underline: Bool { hasUnderlineRule || hidesText }
    /// Decided by the caller of `apply`, never per key.
    private var hasUnderlineRule = false
    /// The page in use hides its text, or has not shown yet that it does not (`HiddenText`).
    public private(set) var hidesText = false
    /// The page gave back a word typed in it.
    public private(set) var showsText = false
    /// The client is a browser, so its page is asked at each word.
    private var mayHideText = false
    /// Whether the page in front hides its text, as the refine helper reads from its address; nil
    /// when nobody tells, and the page is judged by its caret alone.
    public var pageHides: Bool?
    /// The next word may be in another field than the last one.
    private var isElsewhere = false
    /// `pageHides` for the words typed last.
    private var watchedPage: Bool?
    /// The last word typed, until the page is known to show it.
    private var lastWord = ""
    /// The client is a terminal typed in with erase characters (D43); never with `underline`.
    public private(set) var terminal = false
    /// Terminal mode.
    private(set) var terminalComposer = TerminalComposer()
    /// Terminal mode: the keys that came during another one, oldest first.
    private var busyRoutes: [KeyRoute] = []
    /// The sender the marked text was sent to, so a reset that arrives with another sender (or
    /// none) still commits it where it is shown.
    private weak var markedSender: AnyObject?
    private var modifierCopies = ModifierCopies()
    /// D11 "Bản sao phím bổ trợ": characters typed after a ⌘ shortcut key, held until the client
    /// sends again the ⌘ release after it (`ModifierCopies`); nil when nothing is held.
    private var heldKeys: [Unicode.Scalar]?
    /// Tells the latest hold from older ones whose wait is still running.
    private var holdNumber: UInt64 = 0
    /// Tells the latest commit request from older ones whose wait is still running.
    private var commitRequest: UInt64 = 0

    public init(host: Host, options: EngineOptions) {
        self.host = host
        engine = VietEngine(options: options)
    }

    public var isComposing: Bool { engine.isComposing || composer.isComposing }

    // MARK: - Keys

    /// Outcome of one key, for the return value of `handle` and the perf log.
    public struct KeyResult {
        public var consumed = false
        public var kind: PerfLog.Kind = .pass
        #if DEBUG
            /// In-place mode: what the composer did (Debug perf log, `KeyTrace.InPlace`).
            public var inPlace: InPlaceComposer.Outcome?
        #endif

        public init(consumed: Bool = false, kind: PerfLog.Kind = .pass) {
            self.consumed = consumed
            self.kind = kind
        }

        init(_ outcome: InPlaceComposer.Outcome) {
            self.init(consumed: outcome.consumed, kind: outcome.kind)
            #if DEBUG
                inPlace = outcome
            #endif
        }
    }

    /// One key-down event. `withCommand`: ⌘ is down, so an ignored key may be a shortcut the app
    /// runs later than the keys typed after it.
    public func handle(
        _ route: KeyRoute, withCommand: Bool, time: TimeInterval, client: Host.Client, sender: Any
    ) -> KeyResult {
        if heldKeys != nil {
            if case .character(let key) = route {
                heldKeys?.append(key)
                return KeyResult(consumed: true, kind: .held)
            }
            typeHeldKeys(sender: sender)
        }
        if terminal { return handleTerminal(route, client: client) }
        if mayHideText, !hasUnderlineRule { watchPage(before: route, client: client) }
        let result =
            underline
            ? handleMarked(route, client: client, sender: sender)
            : KeyResult(inPlace.handle(route, time: time, engine: &engine, client: client))
        if route == .ignore, withCommand, !underline, modifierCopies.shortcutKey() { holdKeys() }
        return result
    }

    /// Before a key that is not within a word: how a word is typed cannot change within it.
    private func watchPage(before route: KeyRoute, client: Host.Client) {
        guard !isComposing else {
            if !showsText { lastWord = String(String.UnicodeScalarView(engine.shown)) }
            forgetWord(at: route)
            return
        }
        if pageHides != watchedPage {
            watchedPage = pageHides
            pageMayChange()
            setHidesText(false)
        }
        provePage(client)
        if let pageHides {
            if route == .ignore {
                // The characters typed next may be held, and are not judged one by one.
                if pageHides { judge(client, isHidden: true) }
                pageMayChange()
            }
            if case .character(let key) = route, key.properties.isAlphabetic {
                judge(client, isHidden: pageHides)
            }
            return forgetWord(at: route)
        }
        switch route {
        case .character(let key) where key.properties.isAlphabetic: notePageHides(client)
        case .ignore:
            // Perhaps a shortcut that shows another page, or pastes: Google Docs then tells the
            // caret of the pasted text as an ordinary field would.
            notePageHides(client)
            pageMayChange()
        default: break
        }
    }

    /// At the first letter of a word on a page whose address is known. Another one that hides its text
    /// shows it by its caret, after its first word.
    private func judge(_ client: Host.Client, isHidden: Bool) {
        if isHidden { return setHidesText(client.mayBePage) }
        defer { isElsewhere = false }
        if hidesText {
            guard isElsewhere else { return }
            let selected = ClientRange.sanitized(client.selectedRange())
            return setHidesText(HiddenText.mayStayHidden(selected, in: client))
        }
        guard !showsText, !lastWord.isEmpty else { return }
        let selected = ClientRange.sanitized(client.selectedRange())
        if HiddenText.provesHidden(lastWord, selected, in: client) { setHidesText(true) }
    }

    /// Any other key than a character may take the caret away from the last word, or the word itself.
    private func forgetWord(at route: KeyRoute) {
        guard pageHides != nil else { return }
        if case .character = route { return }
        lastWord = ""
    }

    /// The page shows its text once it gives back a word typed in it. One taken for a hidden page is
    /// another only then, even after a click.
    public func provePage(_ client: Host.Client) {
        guard mayHideText, pageHides != true, !showsText, !isComposing, !lastWord.isEmpty else {
            return
        }
        let selected = ClientRange.sanitized(client.selectedRange())
        guard HiddenText.shows(lastWord, before: selected, in: client) else { return }
        showsText = true
        setHidesText(false)
    }

    private func notePageHides(_ client: Host.Client) {
        guard !showsText, !hidesText else { return }
        let selected = ClientRange.sanitized(client.selectedRange())
        setHidesText(HiddenText.looksHidden(selected, in: client))
    }

    private func setHidesText(_ hides: Bool) {
        guard hides != hidesText else { return }
        inPlace.reset(engine: &engine)
        hidesText = hides
    }

    /// The next word may go to another page or field.
    public func pageMayChange() {
        isElsewhere = true
        showsText = false
        lastWord = ""
    }

    /// `endWordText` is what Return, Enter and Tab type; the route does not tell them apart.
    public var endWordText: String?

    /// The line typed in a terminal, for the refine panel (`TerminalComposer.line`); the word
    /// being typed ends as shown.
    public func terminalLine() -> String { terminalComposer.takeLine(engine: &engine) }

    public func replaceTerminalLine(_ old: String, with new: String, client: Host.Client) -> Bool {
        terminal && terminalComposer.replaceLine(old, with: new, engine: &engine, client: client)
    }

    private func handleTerminal(_ route: KeyRoute, client: Host.Client) -> KeyResult {
        let outcome = terminalComposer.handle(
            route, endWordText: endWordText, engine: &engine, client: client)
        if outcome.flushDue {
            host.after(.terminalKey) { [weak self] in
                guard let self else { return }
                reentry.run {
                    guard self.terminal, let client = self.host.makeClient(self.host.sessionSender)
                    else { return }
                    self.terminalComposer.flush(engine: self.engine, client: client)
                }
            }
        }
        var result = KeyResult(consumed: outcome.consumed)
        if outcome.sent {
            result.kind = .commit
        } else if route == .ignore || route.movesCaret {
            result.kind = .reset
        }
        return result
    }

    private func handleMarked(_ route: KeyRoute, client: Host.Client, sender: Any) -> KeyResult {
        let outcome = composer.handle(route, engine: &engine, client: client)
        markedSender = composer.isComposing ? (sender as AnyObject) : nil
        var result = KeyResult(consumed: outcome.consumed)
        switch outcome.call {
        case .none:
            if route == .ignore || route.movesCaret { result.kind = .reset }
        case .setMarkedText:
            result.kind = .mark
        case .insertText:
            result.kind = .commit
        }
        return result
    }

    /// A key that arrives while `reentry` is busy; returns whether it is consumed. A character
    /// typed while others are held stays behind them. Any other key goes to the app untouched, as
    /// the engine is borrowed, and the word ends once the running body is done (D18).
    ///
    /// In a terminal the word goes on: the key is typed as it is and set right afterwards
    /// (`TerminalComposer.absorb`), as fast typing meets this often there.
    public func keyWhileBusy(_ route: KeyRoute, sender: Any?) -> Bool {
        if terminal { return terminalKeyWhileBusy(route, sender: sender) }
        if heldKeys != nil, case .character(let key) = route {
            heldKeys?.append(key)
            return true
        }
        reentry.run { self.reset(sender: sender) }
        return false
    }

    private func terminalKeyWhileBusy(_ route: KeyRoute, sender: Any?) -> Bool {
        busyRoutes.append(route)
        if busyRoutes.count == 1 {
            reentry.run { [self] in
                let routes = busyRoutes
                busyRoutes = []
                guard terminal,
                    let client = host.makeClient(sender) ?? host.makeClient(host.sessionSender)
                else { return }
                terminalComposer.absorb(routes, engine: &engine, client: client)
            }
        }
        guard case .character(let key) = route, let client = host.makeClient(sender) else {
            return false
        }
        client.insertText(
            String(Character(key)), replacementRange: MarkedComposer.notFound)
        return true
    }

    /// ⌘ went up with no key seen (`InPlaceComposer.unseenShortcut`); in-place mode only.
    public func unseenShortcut(time: TimeInterval, client: Host.Client) -> PerfLog.Kind {
        defer { pageMayChange() }
        return inPlace.unseenShortcut(time: time, engine: &engine, client: client).kind
    }

    /// A mouse button went down: the word ends where it is shown before the click moves the
    /// caret; true if marked text was committed.
    public func mouseDown(at time: TimeInterval, sender: Any?) -> Bool {
        if isComposing, !showsText { lastWord = String(String.UnicodeScalarView(engine.shown)) }
        let committed = reset(sender: sender)
        // The app has not moved the caret yet.
        if let client = host.makeClient(sender) { provePage(client) }
        pageMayChange()
        inPlace.noteEvent(at: time)
        return committed
    }

    // MARK: - Characters held after a ⌘ shortcut (D11 "Bản sao phím bổ trợ")

    /// What a modifier change is (`ModifierCopies.changed`). Call it for every change, while
    /// `reentry` is busy too, or the copies after it would be taken for the keyboard's; after
    /// `.copyAfterShortcut`, call `typeHeldKeys`.
    public func modifiersChanged(
        to flags: NSEvent.ModifierFlags, keyCode: UInt16,
        keyboardHolds held: NSEvent.ModifierFlags, at time: TimeInterval
    ) -> ModifierCopies.Change {
        modifierCopies.changed(to: flags, keyCode: keyCode, keyboardHolds: held, at: time)
    }

    /// Holds the characters typed next until the app runs the shortcut, or for
    /// `ModifierCopies.shortcutWait` at most.
    private func holdKeys() {
        heldKeys = []
        holdNumber &+= 1
        let hold = holdNumber
        host.after(.shortcut) { [weak self] in self?.holdRanOut(hold) }
    }

    /// The copy did not come (`ModifierCopies.waitRanOut`).
    private func holdRanOut(_ hold: UInt64) {
        reentry.run { [self] in
            guard hold == holdNumber, heldKeys != nil else { return }
            host.note("shortcut-wait-ran-out")
            typeHeldKeys(sender: host.sessionSender)
            modifierCopies.waitRanOut()
        }
    }

    /// Ends the hold and types the held characters (`InPlaceComposer.typeHeld`), into `sender`
    /// or else the session's own (D18).
    public func typeHeldKeys(sender: Any?) {
        guard let keys = heldKeys else { return }
        dropHeldKeys()
        guard !keys.isEmpty,
            let client = host.makeClient(sender) ?? host.makeClient(host.sessionSender)
        else { return }
        let start = PerfLog.now()
        let outcome = inPlace.typeHeld(keys, engine: &engine, client: client)
        host.heldKeysTyped(outcome, into: client, start: start)
    }

    private func dropHeldKeys() {
        heldKeys = nil
        modifierCopies.stopWaiting()
    }

    // MARK: - Session events

    /// Ends the word without restoring it (D4); true if text was committed. In underline mode
    /// the marked word is committed as shown, to the sender it was shown in if still alive,
    /// else to `sender`.
    @discardableResult
    public func reset(sender: Any?) -> Bool {
        typeHeldKeys(sender: sender)
        terminalComposer.reset(engine: &engine)
        inPlace.reset(engine: &engine)
        guard composer.isComposing else {
            composer.abandon(engine: &engine)  // resets the engine; no text to keep
            return false
        }
        let client = host.makeClient(markedSender) ?? host.makeClient(sender)
        markedSender = nil
        guard let client else {
            // D18: no client to commit to; the app keeps or drops its marked text.
            composer.abandon(engine: &engine)
            host.note("marked-abandoned")
            return false
        }
        return composer.commit(engine: &engine, client: client) == .insertText
    }

    /// A new client may give text (D20) even if the last one did not.
    public func activate() {
        inPlace.activate()
        pageMayChange()
    }

    /// The client proxy changed under the controller: the marked word (if any) is committed to
    /// the old client; characters held for it have no client to go to.
    public func clientChanged() {
        dropHeldKeys()
        reset(sender: nil)
    }

    public func deactivate(sender: Any?) {
        reset(sender: sender)
        modifierCopies.deactivate()
    }

    /// The controller closes: held characters have no client to go to.
    public func close() {
        dropHeldKeys()
        reset(sender: nil)
    }

    /// Applies new settings. A change of mode or engine options in the middle of a word ends the
    /// word without restoring it (D4); a marked word is committed as shown before that.
    public func apply(
        _ settings: LynkKeySettings, underline newUnderline: Bool,
        terminal newTerminal: Bool = false,
        sending: TerminalComposer.Sending = .withKey,
        mayHideText newMayHideText: Bool = false
    ) {
        if newUnderline != hasUnderlineRule || newTerminal != terminal
            || settings.engineOptions != engine.options
        {
            reset(sender: host.sessionSender)
        }
        hasUnderlineRule = newUnderline
        if newMayHideText != mayHideText {
            mayHideText = newMayHideText
            if !newMayHideText { hidesText = false }
        }
        terminal = newTerminal && !newUnderline
        terminalComposer.sending = sending
        if EngineSettings.apply(settings, to: &engine) {
            inPlace.reset(engine: &engine)
            host.note("options-changed")
        }
        // D20 "Thêm dấu cho từ đã gõ" (D15: on by default). Read here, never per key.
        inPlace.addMarksEnabled = settings.addMarksToTypedWords
        terminalComposer.readsBack = settings.addMarksToTypedWords
    }

    // MARK: - Commit asked by the app (D4 "Khi app đòi chốt từ")

    /// The client wants the composition ended now (`commitComposition`). In-place mode waits
    /// `InPlaceComposer.commitSettle` for the `deactivateServer` of a focus or source change
    /// before the word ends as at a word boundary; any other mode or word resets now.
    public func commitRequested(sender: Any?) {
        typeHeldKeys(sender: sender)
        guard !underline, !terminal, host.makeClient(sender) != nil,
            inPlace.commitRequested(engine: &engine)
        else {
            reset(sender: sender)
            return
        }
        commitRequest &+= 1
        let request = commitRequest
        host.after(.commitSettle) { [weak self] in self?.endWordOnCommit(request) }
    }

    /// `request`: the commit request this wait is for; a newer one has its own wait.
    private func endWordOnCommit(_ request: UInt64) {
        reentry.run { [self] in
            guard request == commitRequest, !underline else { return }
            guard let client = host.makeClient(host.sessionSender) else {
                reset(sender: nil)
                return
            }
            switch inPlace.endWordOnCommit(engine: &engine, client: client) {
            case .none: break
            case .restored: host.note("commit-restore")
            case .restoredBeforeWhitespace: host.note("commit-restore-whitespace")
            case .reset: host.note("commit-reset")
            }
        }
    }
}
