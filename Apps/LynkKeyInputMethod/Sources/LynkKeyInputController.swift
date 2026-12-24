import AppKit
import Carbon
import InputMethodKit
import LynkKeyEngine
import LynkKeyInputMethodCore
import LynkKeyShared
import os

/// One instance per client session, owning its own typing state (`TypingSession`): the input
/// method has no global mutable state. IMK's calls and what needs the system (activation,
/// settings, input source, menu, log) stay here.
///
/// Lynk Key has two input modes (D2): Vietnamese, and English, whose keys all go to the app and
/// which exists for the refine panel (D46). An unknown mode ID is Vietnamese (D18).
///
/// The Objective-C name is pinned so Info.plist `InputMethodServerControllerClass` does not
/// depend on the Swift module name.
///
/// IMK calls every method here on the main thread, where the main run loop services the
/// IMKServer connection. Calls into main-actor AppKit types go through `onMain`, which
/// logs and refuses to run rather than trap if that ever stops being true (D18).
@objc(LynkKeyInputController)
final class LynkKeyInputController: IMKInputController {
    /// Re-read at activation and on every change notification.
    private var settings = SettingsStore.inputMethod.load()
    /// `handle` goes through `session.reentry.key`, every other entry point through `outsideKey`.
    private lazy var session = TypingSession(host: self, options: settings.engineOptions)
    /// Keeps the Darwin notification registration alive; dropped when the client closes.
    private var settingsObserver: SettingsChangeObserver?
    /// See `Fault`.
    private static let faults = OnceGate<Fault>()
    /// See `startObservingInputSource`.
    private var sourceObserver: InputSourceObserver?
    /// See `startObservingQuit`.
    private var quitObserver: NSObjectProtocol?
    /// When this controller was last activated (`ProcessInfo.systemUptime`).
    private var activatedAt: TimeInterval = 0
    /// Identity of the last client proxy seen, to reset when the client changes.
    private var clientID: ObjectIdentifier?
    private var activation = ClientActivation()
    private var clientApp: String { activation.app }
    private let perf = PerfLog()
    private var settingsReload = ChangeCoalescer()
    /// The selected input source seen last (`InputSourceChange`), nil if unknown.
    private var lastSourceID: String?
    private var unseenShortcut = UnseenShortcut()
    /// The English mode is selected (`InputMode`).
    private var passesKeys = false
    /// Between `activate` and `deactivateServer`: settings reload in every controller, and only
    /// this one has the app in use.
    private var isActive = false
    var isInUse: Bool { isActive }
    /// What to do by itself in this app when the user pauses (D46); nil for nothing.
    private var writingHelp: WritingHelp?
    /// Whether this app tells where a word is; nil until asked.
    private var tellsPlaces: Bool?
    private var trail = CaretTrail()
    /// The one before the field was last left: some apps leave and enter it within a click.
    private var leftTrail = CaretTrail()
    private var typedLetter = false
    /// In a terminal; `isCounting` while a look at the counts is due.
    private var unseenInput = UnseenInput()
    private var isCounting = false
    /// Modifiers held, for `noteSelectingKeys`.
    private var hadCommand = false
    private var hadShift = false
    private var movedWithShift = false

    // MARK: - Keys

    /// Runs `body` now, or right after the key, reset or reload that is running (`KeyReentry`).
    private func outsideKey(_ body: @escaping () -> Void) {
        session.reentry.run(body)
    }

    override func recognizedEvents(_ sender: Any!) -> Int {
        // Mouse downs reach `handle` so a click resets the word (D4, D11). The click itself
        // always goes to the app (handle returns false). Modifier changes show a ⌘ shortcut
        // the app ran without sending the key here (`UnseenShortcut`), and the copies a client
        // sends again tell when it ran one it did send (`ModifierCopies`).
        let mask: NSEvent.EventTypeMask = [
            .keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown,
        ]
        return Int(truncatingIfNeeded: mask.rawValue)
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        var keySeq: UInt64?
        // `ModifierCopies` sees every modifier change, during a client call too, or the copies
        // after it would be taken for the keyboard's.
        let change = event?.type == .flagsChanged ? modifierChange(event) : nil
        guard
            let consumed = session.reentry.key({
                handleOutsideReentry(event, change: change, client: sender, keySeq: &keySeq)
            })
        else {
            // A modifier change is not a key: the word goes on (`UnseenShortcut` misses at
            // most one ⌘ going up).
            if event?.type == .flagsChanged {
                if change == .copyAfterShortcut {
                    outsideKey { [weak self] in self?.session.typeHeldKeys(sender: sender) }
                }
                return false
            }
            guard let event, event.type == .keyDown else {
                outsideKey { [weak self] in _ = self?.session.reset(sender: sender) }
                return false
            }
            // The word goes on whatever this tells, but the key counts as seen.
            if session.terminal { _ = unseenInput.key(at: event.timestamp, Self.counts()) }
            return session.keyWhileBusy(route(event), sender: sender)
        }
        #if DEBUG
            if let keySeq { perf.captureHandleTail(keySeq: keySeq) }
        #endif
        if event?.type == .keyDown { waitForPause(after: event) }
        return consumed
    }

    /// `keySeq`: set to the perf log's `seq` when this call stored a key record (Debug).
    private func handleOutsideReentry(
        _ event: NSEvent?, change: ModifierCopies.Change?, client sender: Any?,
        keySeq: inout UInt64?
    ) -> Bool {
        let start = PerfLog.now()
        let signpost = PerfLog.signposter.beginInterval("handle")
        defer { PerfLog.signposter.endInterval("handle", signpost) }

        // D18: IMK may pass nil or odd events (seen from the Emoji palette).
        guard let event else { return false }
        if event.type == .keyDown {
            if session.terminal { noteUnseen(before: event, sender: sender) }
            if settings.aiRefine, isActive, !session.terminal {
                nonisolated(unsafe) let controller = self
                _ = onMain(.refine) { SelectionButton.keyDown(in: controller) }
            }
            if takeSuggestion(event, sender: sender) || refuseSuggestion(event) { return true }
            let types = if case .character = route(event) { true } else { false }
            let isReturn = KeyRouter.isReturn(event.keyCode, route(event))
            let isSent = isReturn && !event.modifierFlags.contains(.shift)
            _ = onMain(.refine) {
                WritingWatch.stop()
                if isSent { WritingWatch.sent() }
                WordMarks.key(types: types, isReturn: isReturn)
            }
            if event.modifierFlags.contains(.shift), route(event).movesCaret {
                movedWithShift = true
            }
            if refineKey(event, sender: sender) { return true }
        }
        switch event.type {
        case .keyDown:
            unseenShortcut.noteEvent(modifiers: event.modifierFlags)
        case .flagsChanged:
            if change != .copyAfterShortcut { noteSelectingKeys(event.modifierFlags) }
            // D11 "Sau phím tắt", in-place mode only: in underline mode the word is marked
            // text the app holds (D13), with no caret to check. The modifier change always
            // goes to the app. A copy the client sends again is not a key of the typist.
            let change = change ?? .keyboard
            let unseen = change == .keyboard && unseenShortcut.modifiersChanged(event.modifierFlags)
            #if DEBUG
                captureModifiers(event, change: change, unseen: unseen)
            #endif
            if change == .copyAfterShortcut { session.typeHeldKeys(sender: sender) }
            guard unseen, !session.underline, !session.terminal else { return false }
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            unseenShortcut.noteEvent(modifiers: event.modifierFlags)
            _ = onMain(.refine) {
                RefineFlow.clicked()
                WritingWatch.stop()
            }
            let committed = session.mouseDown(at: event.timestamp, sender: sender)
            keySeq = record(
                KeyResult(kind: committed ? .commit : .reset), start: start,
                eventTime: event.timestamp)
            return false
        default:
            return false
        }
        guard let sender, let client = sender as? IMKTextInput else {
            session.reset(sender: nil)
            perf.note("client-not-text-input", app: clientApp)
            return false
        }
        if activation.keyNeedsActivation { activate(sender, cause: .firstKey) }
        noteClient(sender)
        if event.type == .keyDown { noteCaret(before: event, in: client) }
        if passesKeys { return false }

        let timed = TimedClient(client)
        if event.type == .flagsChanged {
            let kind = session.unseenShortcut(time: event.timestamp, client: timed)
            keySeq = record(
                KeyResult(kind: kind), calls: timed.calls, start: start,
                eventTime: event.timestamp)
            return false
        }
        session.endWordText = event.characters
        if HiddenText.mayBe(in: clientApp) {
            session.pageHides = onMain(.refine) { FrontPage.hidesText(in: clientApp) } ?? nil
        }
        let result = session.handle(
            route(event), withCommand: event.modifierFlags.contains(.command),
            time: event.timestamp, client: timed, sender: sender)
        keySeq = record(result, calls: timed.calls, start: start, eventTime: event.timestamp)
        return result.consumed
    }

    /// `event`: a key-down event, as `characters` throws for any other (D18).
    private func route(_ event: NSEvent) -> KeyRoute {
        KeyRouter.route(
            keyCode: event.keyCode, modifiers: event.modifierFlags, characters: event.characters)
    }

    /// What a modifier change is (`ModifierCopies`), told from what the keyboard holds (HID
    /// system state).
    private func modifierChange(_ event: NSEvent?) -> ModifierCopies.Change? {
        guard let event else { return nil }
        let held = NSEvent.ModifierFlags(
            rawValue: UInt(CGEventSource.flagsState(.hidSystemState).rawValue))
        return session.modifiersChanged(
            to: event.modifierFlags, keyCode: event.keyCode, keyboardHolds: held,
            at: ProcessInfo.processInfo.systemUptime)
    }

    private typealias KeyResult = TypingSession<LynkKeyInputController>.KeyResult

    #if DEBUG
        /// Logs a modifier change with the keyboard's own state (`ModifierTrace`).
        private func captureModifiers(_ event: NSEvent, change: ModifierCopies.Change, unseen: Bool)
        {
            let sinceChange = CGEventSource.secondsSinceLastEventType(
                .hidSystemState, eventType: .flagsChanged)
            let flags = event.modifierFlags
            let held = CGEventSource.flagsState(.hidSystemState)
            perf.captureModifiers {
                ModifierTrace(
                    keyCode: event.keyCode, command: flags.contains(.command),
                    shift: flags.contains(.shift),
                    commandHeld: held.contains(.maskCommand),
                    sinceKeyboardChangeNs: sinceChange.isFinite ? Int64(sinceChange * 1e9) : -1,
                    flagsRaw: UInt64(flags.rawValue), heldRaw: held.rawValue,
                    copy: change != .keyboard, unseen: unseen, app: clientApp,
                    eventNs: PerfLog.eventNs(event.timestamp), atNs: 0)
            }
        }
    #endif

    /// Debug perf log (D8): the `seq` of the key record stored, nil if none. `start`:
    /// `PerfLog.now()` when `handle` began; `eventTime`: the event's `timestamp`. Called once
    /// every decision and client call of the key is done.
    private func record(
        _ result: KeyResult, calls: ClientCallTimeline = ClientCallTimeline(), start: UInt64,
        eventTime: TimeInterval
    ) -> UInt64? {
        #if DEBUG
            let handleEnd = PerfLog.now()
            return perf.capture {
                KeyTrace(
                    kind: result.kind, app: clientApp, startNs: start,
                    eventNs: PerfLog.eventNs(eventTime),
                    handleEndNs: handleEnd, calls: calls,
                    inPlace: result.inPlace.map(KeyTrace.InPlace.init))
            }
        #else
            return nil
        #endif
    }

    // MARK: - Session state (D11 resets)

    /// Resets when the client proxy changes under this controller.
    private func noteClient(_ sender: Any) {
        let id = ObjectIdentifier(sender as AnyObject)
        if clientID != id {
            if clientID != nil {
                endRefine()
                session.clientChanged()
                perf.note("client-changed", app: clientApp)
            }
            clientID = id
            session.activate()
        }
    }

    override func activateServer(_ sender: Any!) {
        super.activateServer(sender)
        outsideKey { [self] in activate(sender, cause: .server) }
    }

    private enum ActivationCause {
        case server
        /// A key reached a controller IMK never activated (`ClientActivation`).
        case firstKey
    }

    private func activate(_ sender: Any?, cause: ActivationCause) {
        // A client uses this process: a user launch must not quit it (main.swift).
        NotificationCenter.default.post(name: .lynkKeyClientActivated, object: nil)
        isActive = true
        // ⌘Tab leaves with ⌘ down and comes back with it: its release here selects nothing.
        (hadCommand, hadShift, movedWithShift) = (false, false, false)
        tellsPlaces = nil
        if !trail.isEmpty { leftTrail = trail }
        trail.clear()
        session.reset(sender: sender)
        unseenInput = UnseenInput()
        unseenShortcut.reset()
        activatedAt = ProcessInfo.processInfo.systemUptime
        // The source this activation is for: a change notification compares with it.
        lastSourceID = readSourceID()
        passesKeys = InputMode.passesKeys(lastSourceID)
        session.activate()
        startObservingSettings()
        startObservingInputSource()
        startObservingQuit()
        // D18: a nil sender must not keep the previous app's ID (and its underline rule).
        clientID = sender.map { ObjectIdentifier($0 as AnyObject) }
        readClientApp(sender)
        // Catch up on changes missed while no observer was registered; after `clientApp` is
        // known, so the app's rule applies (D5).
        apply(SettingsStore.inputMethod.load())
        switch cause {
        case .server: perf.note("activate", app: clientApp)
        case .firstKey: perf.note("activate-first-key", app: clientApp)
        }
        #if DEBUG
            // D8: when focus went to an app in underline mode is typing metadata, so Release
            // logs nothing per activation.
            if session.underline {
                settingsLogger.notice("event=underline-on app=\(self.clientApp, privacy: .public)")
            }
        #endif
    }

    /// One `bundleIdentifier()` call per activation (N3); `ClientActivation` picks the app.
    private func readClientApp(_ sender: Any?) {
        activation.activate(
            clientBundleID: { (sender as? IMKTextInput)?.bundleIdentifier() },
            frontmost: {
                onMain(.frontmostApp) { NSWorkspace.shared.frontmostApplication?.bundleIdentifier }
                    ?? nil
            })
        if activation.appSource == .frontmost {
            perf.note("client-bundle-id-frontmost", app: clientApp)
        }
    }

    override func deactivateServer(_ sender: Any!) {
        outsideKey { [self] in
            endRefine()
            isActive = false
            nonisolated(unsafe) let controller = self
            _ = onMain(.refine) {
                SelectionButton.stop(for: controller)
                WritingWatch.stop()
                WordMarks.leave(controller)
            }
            session.deactivate(sender: sender)
            unseenShortcut.reset()
            perf.note("deactivate", app: clientApp)
            #if DEBUG
                perf.drain(.deactivate)
            #endif
        }
        super.deactivateServer(sender)
    }

    /// The client wants the composition ended now: focus or input source change, or a key the
    /// app keeps for itself (Tab in Sublime Text).
    /// super is not called: its default would insert `composedString`, which Lynk Key does not use.
    override func commitComposition(_ sender: Any!) {
        outsideKey { [self] in
            perf.note("commit-composition", app: clientApp)
            session.commitRequested(sender: sender)
        }
    }

    override func inputControllerWillClose() {
        nonisolated(unsafe) let controller = self
        _ = onMain(.refine) {
            SelectionButton.stop(for: controller)
            WritingWatch.stop(for: controller)
        }
        outsideKey { [self] in session.close() }
        settingsObserver = nil
        sourceObserver = nil
        if let quitObserver { NotificationCenter.default.removeObserver(quitObserver) }
        quitObserver = nil
        super.inputControllerWillClose()
    }

    // MARK: - Quit requested by the host app (upgrade, uninstall)

    /// The process is about to exit (main.swift): end the word like any reset (D4), so a
    /// marked word is committed rather than left to a process that is gone.
    private func startObservingQuit() {
        guard quitObserver == nil else { return }
        let target = WeakController(self)
        quitObserver = NotificationCenter.default.addObserver(
            forName: .lynkKeyQuitRequested, object: nil, queue: nil
        ) { _ in
            guard LynkKeyInputController.isOnMain(.quitRequest) else { return }
            target.controller?.quitRequested()
        }
    }

    private func quitRequested() {
        outsideKey { [self] in
            let committed = session.reset(sender: sessionSender)
            if committed { perf.note("quit-commit", app: clientApp) }
        }
    }

    // MARK: - Input source changes IMK may not report

    /// Ends the word on a switch of input source that IMK does not report with
    /// `deactivateServer`/`activateServer` (Architecture.md, "Đổi nguồn đầu vào không qua
    /// `activateServer`"). `InputSourceChange` tells a real switch; a notification right
    /// after this controller's own activation is its echo (`activationEcho`) and is ignored,
    /// so keys typed right after a switch keep their word.
    private func startObservingInputSource() {
        guard sourceObserver == nil else { return }
        let target = WeakController(self)
        sourceObserver = InputSourceObserver {
            guard LynkKeyInputController.isOnMain(.inputSourceChange) else { return }
            target.controller?.inputSourceDidChange()
        }
    }

    /// Notifications this soon after an activation are taken as the echo of the switch
    /// that caused it.
    static let activationEcho: TimeInterval = 0.5

    /// One TIS read (`InputSourceChange.currentSourceID`). Without an ID every source
    /// notification ends the word, so a nil read is a fault of Lynk Key.
    private func readSourceID() -> String? {
        let id = InputSourceChange.currentSourceID()
        if id == nil, Self.faults.firstTime(.sourceUnread) {
            settingsLogger.error("event=source-unread")
        }
        return id
    }

    private func inputSourceDidChange() {
        outsideKey { [self] in
            let current = readSourceID()
            let ends = InputSourceChange.endsWord(
                previous: lastSourceID, current: current,
                ownBundleID: Bundle.main.bundleIdentifier)
            lastSourceID = current
            if ends, let current { passesKeys = InputMode.passesKeys(current) }
            let now = ProcessInfo.processInfo.systemUptime
            // Debug only (PerfLog): a notification that changed nothing, kept so a run can
            // tell "never delivered" from "delivered and ignored".
            if !ends, session.isComposing {
                perf.note("source-unchanged-kept", app: clientApp)
            }
            guard ends, now - activatedAt >= Self.activationEcho else { return }
            let hadWord = session.isComposing
            session.reset(sender: sessionSender)
            if hadWord { perf.note("source-changed-reset", app: clientApp) }
        }
    }

    // MARK: - Shared settings

    /// Registers for the settings change notification once per controller; each controller
    /// re-reads the store itself, so no registry of live controllers is needed.
    private func startObservingSettings() {
        guard settingsObserver == nil else { return }
        let target = WeakController(self)
        // Delivered on the main queue, where IMK also calls this controller, so the
        // engine is never touched from two threads.
        settingsObserver = SettingsStore.inputMethod.observeChanges(on: .main) {
            guard LynkKeyInputController.isOnMain(.settingsChange) else { return }
            target.controller?.settingsDidChange()
        }
        if settingsObserver == nil, Self.faults.firstTime(.observeFailed) {
            settingsLogger.error("event=observe-failed (changes apply at next activation)")
        }
    }

    /// Changes that come in a burst are read once (`ChangeCoalescer`).
    private func settingsDidChange() {
        guard settingsReload.noteChange() else { return }
        let target = WeakController(self)
        DispatchQueue.main.asyncAfter(deadline: .now() + ChangeCoalescer.delay) {
            guard LynkKeyInputController.isOnMain(.settingsReload) else { return }
            target.controller?.reloadSettings()
        }
    }

    private func reloadSettings() {
        settingsReload.willReload()
        outsideKey { [self] in apply(SettingsStore.inputMethod.load()) }
    }

    /// Applies new settings to this controller (`TypingSession.apply`).
    private func apply(_ new: LynkKeySettings) {
        settings = new
        let sending = Self.debugList(TerminalMode.debugSendingKey).first.flatMap(
            TerminalComposer.Sending.init(rawValue:))
        session.apply(
            new,
            underline: sending == nil
                && UnderlineMode.isOn(
                    settings: new, bundleID: clientApp, debugForced: Self.debugForcedUnderline()),
            terminal: TerminalMode.isOn(
                settings: new, bundleID: clientApp, debugForced: sending != nil),
            sending: sending ?? .withKey, mayHideText: HiddenText.mayBe(in: clientApp))
        let help = session.terminal ? nil : new.writingHelp
        if help != writingHelp, isActive {
            _ = onMain(.refine) {
                WritingWatch.stop()
                WordMarks.clear()
            }
        }
        writingHelp = help
        updateSelectionButton()
    }

    /// The button beside selected text (D46): while the switch is on, except in a terminal, whose
    /// selection an input method cannot read.
    private func updateSelectionButton() {
        guard isActive else { return }
        nonisolated(unsafe) let controller = self
        let (on, terminal) = (settings.aiRefine, session.terminal)
        _ = onMain(.refine) {
            if !on {
                SelectionButton.turnOff()
            } else if terminal {
                SelectionButton.stop(for: nil)
            } else {
                SelectionButton.start(for: controller)
            }
        }
    }

    /// Asked once or twice after a drag or a double click, never per key (N3).
    @MainActor
    func selectedRange() -> NSRange? {
        guard !IsSecureEventInputEnabled(), let client = client() as? IMKTextInput else {
            return nil
        }
        return RefineSelection.selectedRange(TimedClient(client))
    }

    /// Where the button of selected text stands; nil when the app does not tell.
    ///
    /// - Parameter pointer: where the mouse ended selecting, which is on the line that matters but
    ///   often far past the text; nil when keys selected.
    @MainActor
    func buttonSpot(of selected: NSRange, pointer: CGPoint?, clicks: Int) -> SelectionSpot? {
        guard let client = client() as? IMKTextInput else { return nil }
        let end = selected.location + selected.length
        if let last = lines(of: NSRange(location: end - 1, length: 1), in: client).first {
            let next = lines(of: NSRange(location: end, length: 1), in: client).first
            return SelectionSpot(last: last, next: next)
        }
        let window = Self.frontWindow() ?? .infinite
        guard let start = caretRect(in: client), window.intersects(start) else { return nil }
        let length = client.length()
        return SelectionSpot(
            start: start, length: selected.length, pointer: pointer, clicks: clicks,
            endsText: length != NSNotFound && length > 0 && end >= length, right: window.maxX)
    }

    @MainActor
    func refineSelection() {
        outsideKey { [self] in startRefine(sender: client(), fromButton: true) }
    }

    /// Bundle IDs forced into underline mode for trials (`UnderlineMode.debugForceKey`).
    private static func debugForcedUnderline() -> [String] {
        debugList(UnderlineMode.debugForceKey)
    }

    /// Debug builds only: the array of bundle IDs under global defaults key `key`. Read at
    /// activation and on settings changes, never per key. Release builds read nothing.
    private static func debugList(_ key: String) -> [String] {
        #if DEBUG
            let any = kCFPreferencesAnyApplication
            // Pick up a `defaults write -g` made since the last read.
            CFPreferencesAppSynchronize(any)
            let value = CFPreferencesCopyAppValue(key as CFString, any)
            return (value as? [Any])?.compactMap { $0 as? String } ?? []
        #else
            return []
        #endif
    }

    // MARK: - Input mode (D2)

    /// IMK reports the selected input mode here (D2). Any value ends the word without a restore
    /// (D4); one that is not a mode ID changes nothing else (D18).
    override func setValue(_ value: Any!, forTag tag: Int, client sender: Any!) {
        // D18: a nil value carries nothing to store; super is not given it.
        if let value { super.setValue(value, forTag: tag, client: sender) }
        guard tag == kTextServiceInputModePropertyTag else { return }
        outsideKey { [self] in
            endRefine()
            session.reset(sender: sender)
            // Keys of the English mode do not come to the session, whatever page they went to.
            session.pageMayChange()
            if let id = value as? String { passesKeys = InputMode.passesKeys(id) }
        }
    }

    // MARK: - What a terminal does not pass on (D43)

    /// Forgets the word and the line when a click or a key went past the input method.
    private func noteUnseen(before event: NSEvent, sender: Any?) {
        if unseenInput.key(at: event.timestamp, Self.counts()) {
            session.reset(sender: sender)
            perf.note("terminal-unseen-input", app: clientApp)
        }
        if !isCounting { count(after: UnseenInput.settle) }
    }

    /// Looks at the counts once the keys have rested.
    private func count(after wait: TimeInterval) {
        isCounting = true
        let target = WeakController(self)
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            guard let controller = target.controller else { return }
            controller.isCounting = false
            let now = ProcessInfo.processInfo.systemUptime
            if let left = controller.unseenInput.rested(Self.counts(), at: now), controller.isActive
            {
                controller.count(after: left)
            }
        }
    }

    /// How many, not which: macOS asks for no permission.
    private static func counts() -> UnseenInput.Reading {
        let state = CGEventSourceStateID.combinedSessionState
        var (start, since) = (0.0, 0.0)
        // Read again when this process was held up between the two clocks.
        for _ in 0..<3 {
            start = ProcessInfo.processInfo.systemUptime
            since = CGEventSource.secondsSinceLastEventType(state, eventType: .keyDown)
            if ProcessInfo.processInfo.systemUptime - start < 0.000_3 { break }
        }
        return UnseenInput.Reading(
            keys: CGEventSource.counterForEventType(state, eventType: .keyDown),
            clicks: CGEventSource.counterForEventType(state, eventType: .leftMouseDown),
            lastKey: start - since)
    }

    // MARK: - Refine panel (D46)

    /// ⌘ went up (⌘A selects all, and the app may run it without sending the key here), or ⇧ went
    /// up after a key that moves the caret: there may be a selection now.
    private func noteSelectingKeys(_ flags: NSEvent.ModifierFlags) {
        let (command, shift) = (flags.contains(.command), flags.contains(.shift))
        let mayHaveSelected = (hadCommand && !command) || (hadShift && !shift && movedWithShift)
        (hadCommand, hadShift) = (command, shift)
        if !shift { movedWithShift = false }
        guard mayHaveSelected, isActive, settings.aiRefine, !session.terminal else { return }
        _ = onMain(.refine) { SelectionButton.keyboardSelected() }
    }

    // MARK: - Help while writing (D46)

    private func waitForPause(after event: NSEvent?) {
        guard writingHelp != nil, isActive, let event,
            event.modifierFlags.isDisjoint(with: [.command, .control]),
            event.keyCode != KeyRouter.keyEscape,
            // It sends the message, or begins a paragraph with nothing in it yet.
            !KeyRouter.isReturn(event.keyCode, route(event))
        else { return }
        nonisolated(unsafe) let controller = self
        _ = onMain(.refine) { WritingWatch.wait(for: controller) }
    }

    /// The user paused: reads the paragraph and asks the helper about it.
    ///
    /// Not inside `outsideKey`: the reads touch no typing state, and a key that arrives during one
    /// of them must be handled as usual, not passed on raw. `isCurrent` is false after such a key.
    @MainActor
    func checkWriting(while isCurrent: () -> Bool) {
        if writingHelp != nil, tellsPlaces != true, let client = client() as? IMKTextInput {
            noteCaret(in: client)
        }
        WordMarks.refresh()
        guard isCurrent(), session.reentry.isIdle, writingHelp != nil, isActive, !RefineFlow.isOpen,
            !IsSecureEventInputEnabled(), let client = client() as? IMKTextInput,
            case .success(let selection) = RefineSelection.read(
                TimedClient(client), reach: RefineSelection.checkReach),
            isCurrent(),
            let wanted = settings.writingHelp(
                in: clientApp, suggests: WritingWatch.allows(selection.text)),
            let help = selection.help(wanted)
        else { return }
        let place = place(at: selection.caret, in: client)
        guard isCurrent() else { return }
        WritingWatch.ask(
            help,
            RefineRequest(
                id: UUID(), app: clientApp, before: selection.before, selection: selection.text,
                after: selection.after, caret: selection.caretInText),
            selection, at: place)
        if settings.asksAboutChat(in: clientApp), WritingWatch.allows(selection.text),
            let service = settings.aiService,
            selection.help(WritingHelp(versions: true)) != nil
        {
            WritingWatch.askAboutChat(in: clientApp, service.name)
        }
    }

    /// The answer to `ChatQuestionView`.
    @MainActor
    func letServiceRead(_ isAllowed: Bool, in app: String) {
        let store = SettingsStore.inputMethod
        var new = store.load()
        new.letServiceRead(isAllowed, in: app)
        save(new, to: store)
    }

    /// Puts a version in place of the message it was made of.
    @MainActor
    func use(_ version: String, for selection: RefineSelection) {
        edit { client in _ = selection.replace(with: version, in: client) }
    }

    /// Types the suggested words at the caret.
    @MainActor
    func add(_ words: String, to selection: RefineSelection) {
        edit { client in _ = selection.insert(words, in: client) }
    }

    /// Esc, while something is suggested, ends the suggestions for this message.
    private func refuseSuggestion(_ event: NSEvent) -> Bool {
        guard event.keyCode == KeyRouter.keyEscape,
            event.modifierFlags.isDisjoint(with: [.command, .control, .option, .shift])
        else { return false }
        return onMain(.refine) { WritingWatch.refuse() } ?? false
    }

    /// Tab, while words are suggested, types them; in a chat, it takes the first version. Only when
    /// `GlobalShortcuts` could not hold the key.
    private func takeSuggestion(_ event: NSEvent, sender: Any?) -> Bool {
        guard writingHelp?.next == true || writingHelp?.versions == true,
            event.keyCode == KeyRouter.keyTab,
            event.modifierFlags.isDisjoint(with: [.command, .control, .option, .shift]),
            let client = sender as? IMKTextInput,
            let next = onMain(.refine, { WritingWatch.takeSuggestion() }) ?? nil
        else { return false }
        session.reset(sender: sender)
        if next.isWhole {
            return next.selection.replace(with: next.text, in: TimedClient(client))
        }
        return next.selection.insert(next.text, in: TimedClient(client))
    }

    /// Whether the user is still where `selection` was read; true while a key is being handled.
    @MainActor
    func stands(_ selection: RefineSelection) -> Bool {
        guard session.reentry.isIdle else { return true }
        guard isActive, let client = client() as? IMKTextInput else { return false }
        return selection.stands(in: TimedClient(client))
    }

    @MainActor
    func caretLocation() -> Int? {
        guard session.reentry.isIdle, let client = client() as? IMKTextInput else { return nil }
        let caret = client.selectedRange().location
        return caret == NSNotFound ? nil : caret
    }

    /// Whether the app still shows the marked words; true while a key is being handled.
    @MainActor
    func stands(_ list: MistakeList) -> Bool {
        guard session.reentry.isIdle, !IsSecureEventInputEnabled(),
            let client = client() as? IMKTextInput
        else { return true }
        return list.stands(in: TimedClient(client))
    }

    /// Which marks the app still shows, and where; nil while a key is being handled.
    @MainActor
    func measure(_ list: MistakeList) -> (MistakeList, [(id: UUID, rects: [CGRect])])? {
        guard session.reentry.isIdle, !IsSecureEventInputEnabled(),
            let client = client() as? IMKTextInput
        else { return nil }
        var list = list
        list.verify(TimedClient(client))
        // The marked words are where they were, so it is the same field.
        if trail.isEmpty, !list.marks.isEmpty { trail = leftTrail }
        leftTrail.clear()
        let window = Self.frontWindow() ?? .infinite
        let places = list.marks.compactMap { mark -> (id: UUID, rects: [CGRect])? in
            let rects = lines(of: mark.range, in: client).filter { window.contains($0) }
            return rects.isEmpty ? nil : (mark.id, rects)
        }
        return (list, places)
    }

    /// Changes the text for a click on a panel of Lynk Key; the word being typed has ended.
    @MainActor
    func edit(_ body: @escaping (TimedClient) -> Void) {
        outsideKey { [self] in
            guard !IsSecureEventInputEnabled(), let client = client() as? IMKTextInput else {
                return
            }
            session.reset(sender: sessionSender)
            body(TimedClient(client))
            session.reset(sender: sessionSender)
        }
    }

    func replaceLine(_ old: String, with new: String, _ client: TimedClient) -> Bool {
        session.replaceTerminalLine(old, with: new, client: client)
    }

    /// Where `range` is on the screen, one rectangle per line it stands on.
    @MainActor
    private func lines(of range: NSRange, in client: IMKTextInput, most: Int = 3) -> [CGRect] {
        if tellsPlaces != false, let caret = caretRect(in: client) {
            let here = NSRange(location: client.selectedRange().location, length: 0)
            let told = client.firstRect(forCharacterRange: here, actualRange: nil)
            // AppKit's fields answer `firstRect` one line too high (macOS 26.5), and Chromium does
            // not answer it: the caret, which both tell right, shows by how much.
            tellsPlaces = told.height > 0 && abs(told.minX - caret.minX) < 3
            if tellsPlaces == true {
                return lines(of: range, in: client, lower: told.minY - caret.minY, most: most)
            }
        }
        return trail.rect(of: range).map { [$0] } ?? []
    }

    /// The words of a text as the app draws them; empty when it does not tell where each is and in
    /// what font, as Chromium does not.
    @MainActor
    func textWords(_ range: NSRange) -> [TextShimmer.Word] {
        guard let client = client() as? IMKTextInput,
            !lines(of: range, in: client, most: 1).isEmpty, tellsPlaces == true,
            let text = client.attributedSubstring(from: range), text.length == range.length
        else { return [] }
        var words: [TextShimmer.Word] = []
        let string = text.string as NSString
        string.enumerateSubstrings(
            in: NSRange(location: 0, length: string.length), options: .byComposedCharacterSequences
        ) { character, place, _, _ in
            guard let character, character.contains(where: { !$0.isWhitespace }) else { return }
            if let last = words.last, last.range.location + last.range.length == place.location {
                words[words.count - 1].range.length += place.length
            } else {
                words.append(TextShimmer.Word(range: place))
            }
        }
        guard words.count <= TextShimmer.most else { return [] }
        #if DEBUG
            let start = PerfLog.now()
            let count = words.count
            defer {
                let ms = Double(PerfLog.now() - start) / 1_000_000
                settingsLogger.notice(
                    "event=text-words count=\(count, privacy: .public) ms=\(ms, privacy: .public)")
            }
        #endif
        for index in words.indices {
            let place = words[index].range
            let there = NSRange(location: range.location + place.location, length: place.length)
            // A word broken over two lines has two rectangles, and is not drawn.
            let rects = lines(of: there, in: client, most: 2)
            guard rects.count == 1,
                let font = text.attribute(.font, at: place.location, effectiveRange: nil) as? NSFont
            else { continue }
            words[index].line = NSAttributedString(
                string: string.substring(with: place), attributes: [.font: font])
            words[index].font = font
            words[index].rect = rects[0]
        }
        return words.filter { $0.line != nil && $0.fits }
    }

    /// Where a whole text is, for the light that runs over it; empty when the app does not tell.
    @MainActor
    func textLines(_ range: NSRange) -> [CGRect] {
        guard let client = client() as? IMKTextInput else { return [] }
        let told = lines(of: range, in: client, most: 40)
        return told.isEmpty ? trail.lines(of: range) : told
    }

    @MainActor
    private func lines(
        of range: NSRange, in client: IMKTextInput, lower shift: CGFloat, most: Int
    ) -> [CGRect] {
        var rects: [CGRect] = []
        var rest = range
        while rest.length > 0, rects.count < most {
            var actual = NSRange(location: NSNotFound, length: 0)
            let rect = client.firstRect(forCharacterRange: rest, actualRange: &actual)
            guard rect.width > 0, rect.height > 0, rect.height < 1_000 else { break }
            rects.append(rect.offsetBy(dx: 0, dy: -shift))
            guard actual.location == rest.location, actual.length > 0, actual.length < rest.length
            else { break }
            rest = NSRange(
                location: rest.location + actual.length, length: rest.length - actual.length)
        }
        return rects
    }

    /// At the edge of a word, notes where the caret is, for an app that tells nothing else. The
    /// key has not been handled yet, so the app has drawn the ones before it.
    private func noteCaret(before event: NSEvent, in client: IMKTextInput) {
        guard let writingHelp, writingHelp.spelling || writingHelp.grammar, tellsPlaces != true,
            !session.terminal
        else { return }
        let typesLetter = event.characters?.first.map { $0.isLetter || $0.isNumber } ?? false
        defer { typedLetter = typesLetter }
        guard typesLetter != typedLetter else { return }
        noteCaret(in: client)
    }

    private func noteCaret(in client: IMKTextInput) {
        let selected = client.selectedRange()
        guard selected.location != NSNotFound, selected.length == 0,
            let rect = caretRect(in: client)
        else { return }
        trail.note(selected.location, rect)
    }

    /// The words are elsewhere on the screen: scrolled, or the window moved.
    @MainActor
    func placesMoved() {
        trail.clear()
        leftTrail.clear()
    }

    /// Where the caret is on the screen, or the bottom left of the app's window when the app does
    /// not tell.
    @MainActor
    private func place(at position: Int, in client: IMKTextInput) -> CGRect {
        if position != client.selectedRange().location,
            let first = lines(of: NSRange(location: position, length: 1), in: client).first
        {
            return CGRect(x: first.minX, y: first.minY, width: 1, height: first.height)
        }
        if let caret = caretRect(in: client) { return caret }
        let window = Self.frontWindow() ?? CGRect(origin: NSEvent.mouseLocation, size: .zero)
        return CGRect(x: window.minX + 24, y: window.minY + 48, width: 1, height: 18)
    }

    /// The frame of the frontmost app's first window, which needs no permission.
    @MainActor
    private static func frontWindow() -> CGRect? {
        guard let app = NSWorkspace.shared.frontmostApplication?.processIdentifier,
            let list = CGWindowListCopyWindowInfo(
                [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]],
            let info = list.first(where: {
                $0[kCGWindowOwnerPID as String] as? pid_t == app
                    && $0[kCGWindowLayer as String] as? Int == 0
            }),
            let bounds = info[kCGWindowBounds as String] as? NSDictionary,
            let rect = CGRect(dictionaryRepresentation: bounds),
            let height = NSScreen.screens.first?.frame.height
        else { return nil }
        // Window lists count from the top of the first screen.
        return CGRect(
            x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
    }

    /// A key while the menu or the bar is open, or the shortcut that opens the menu; true when it
    /// is consumed.
    private func refineKey(_ event: NSEvent, sender: Any?) -> Bool {
        let (key, code) = (route(event), event.keyCode)
        if onMain(.refine, { RefineFlow.key(key, keyCode: code) }) == true {
            return true
        }
        guard
            settings.shortcuts[.help]?.matches(keyCode: event.keyCode, flags: event.modifierFlags)
                == true
        else { return false }
        return startRefine(sender: sender, fromButton: false)
    }

    #if DEBUG
        /// What the page tells about itself: numbers, and characters only when they are invisible.
        private static func probe(_ client: IMKTextInput) {
            let sel = client.selectedRange()
            func char(_ location: Int) -> String {
                guard location >= 0,
                    let text = client.attributedSubstring(
                        from: NSRange(location: location, length: 1))?.string,
                    let scalar = text.unicodeScalars.first
                else { return "nil" }
                let shown = scalar.properties.isAlphabetic || (0x21...0x7E).contains(scalar.value)
                return shown ? "chữ" : String(scalar.value, radix: 16)
            }
            settingsLogger.notice(
                "event=probe sel=\(sel.location),\(sel.length) before=\(char(sel.location - 1), privacy: .public) at=\(char(sel.location), privacy: .public) after=\(char(sel.location + sel.length), privacy: .public) then=\(char(sel.location + sel.length + 1), privacy: .public)"
            )
        }
    #endif

    /// The page of a browser gave back what was typed in it (`HiddenText`), or its address tells that
    /// it does.
    var pageShowsText: Bool { session.showsText || session.pageHides == false }

    /// How the request line of the menu is typed: Vietnamese, or as the keys are in English mode.
    var askOptions: EngineOptions? { passesKeys ? nil : settings.engineOptions }

    /// Reads the text and opens the menu; false when the shortcut belongs to the app: the switch
    /// is off, a password field is in use, or there is nothing to read.
    @discardableResult
    private func startRefine(sender: Any?, fromButton: Bool) -> Bool {
        guard settings.aiRefine, !IsSecureEventInputEnabled(),
            let client = sender as? IMKTextInput
        else { return false }
        nonisolated(unsafe) let controller = self
        nonisolated(unsafe) let text = client
        @MainActor func place(_ position: Int) -> CGRect {
            fromButton ? SelectionButton.place : controller.place(at: position, in: text)
        }
        func request(_ before: String, _ selection: String, _ after: String) -> RefineRequest {
            RefineRequest(
                id: UUID(), app: clientApp, before: before, selection: selection, after: after)
        }
        if session.terminal {
            let line = session.terminalLine()
            let isEmpty = line.allSatisfy(\.isWhitespace)
            guard fromButton || !isEmpty else { return false }
            let asked = request("", line, "")
            _ = onMain(.refine) {
                let place = place(0)
                if isEmpty {
                    RefineFlow.notice("Lynk can’t read the text here", at: place)
                } else {
                    RefineFlow.open(.line(line), asked, at: place, for: controller)
                }
            }
            return true
        }
        session.reset(sender: sender)
        #if DEBUG
            Self.probe(client)
        #endif
        session.provePage(TimedClient(client))
        // What such a page gives as the paragraph is not the user's.
        let read =
            session.hidesText && RefineSelection.selectedRange(TimedClient(client)) == nil
            ? .failure(.nothingToRead) : RefineSelection.read(TimedClient(client))
        switch read {
        case .failure(.nothingToRead)
        where fromButton || RefineSelection.selectedRange(TimedClient(client)) != nil:
            // Selected, and the app keeps it to itself: the user's own ⌘C hands it over.
            let asked = request("", "", "")
            _ = onMain(.refine) {
                RefineFlow.openCopied(
                    asked, hasButton: fromButton, at: place(0),
                    for: controller)
            }
        case .failure(.nothingToRead)
        where !fromButton && settings.aiService != nil:
            guard let blank = RefineSelection.blank(TimedClient(client)) else { return false }
            let asked = request(blank.before, "", blank.after)
            _ = onMain(.refine) {
                RefineFlow.open(
                    .document(blank), asked,
                    at: place(blank.range.location),
                    for: controller)
            }
        case .failure(let failure):
            guard fromButton || failure == .tooLong else { return false }
            _ = onMain(.refine) {
                RefineFlow.notice(
                    failure == .tooLong
                        ? "This text is too long" : "Lynk can’t read the text here",
                    at: place(0))
            }
        case .success(let selection)
        where !selection.isSelected && HiddenText.mayBe(in: clientApp) && !pageShowsText:
            // The page has not shown that this is the user's paragraph; a wrong one would be lost.
            _ = onMain(.refine) {
                RefineFlow.notice(
                    "Select the text first",
                    at: place(selection.range.location))
            }
        case .success(let selection):
            let asked = request(selection.before, selection.text, selection.after)
            _ = onMain(.refine) {
                RefineFlow.open(
                    .document(selection), asked,
                    at: place(selection.range.location), for: controller)
            }
        }
        return true
    }

    /// Where the caret is on the screen; nil when the app does not tell. Index 0 is the caret when
    /// nothing is marked, in AppKit and Chromium alike.
    private func caretRect(in client: IMKTextInput) -> CGRect? {
        var rect = NSRect.zero
        _ = client.attributes(forCharacterIndex: 0, lineHeightRectangle: &rect)
        guard rect.height > 0, rect.height < 1_000, rect.origin != .zero else { return nil }
        return rect
    }

    /// The user left the field: what is open closes, unless the field was left for the menu itself.
    private func endRefine() {
        _ = onMain(.refine) {
            if !RefineFlow.hasKeys, !RefineFlow.returnsKeys { RefineFlow.close() }
        }
    }

    /// A message of the helper. Any process can send one, so only an ID waited for counts; `.page` has
    /// none and goes to `FrontPage`.
    @MainActor
    func refineMessage(_ message: RefineMessage) {
        switch message {
        case .answer(let id, let text, let changes): RefineFlow.answer(id, text, changes)
        case .failed(let id, let problem): RefineFlow.failed(id, problem)
        case .found(let id, let mistakes): WritingWatch.found(mistakes, for: id)
        case .suggestion(let id, let text): WritingWatch.suggest(text, for: id)
        case .versions(let id, let versions): WritingWatch.offer(versions, for: id)
        case .prepare, .refine, .check, .ignore, .cancel, .readScreen, .readCopied,
            .readSelection, .offerAnywhere, .lookForUpdate, .page:
            break
        }
    }

    // MARK: - Input menu

    override func menu() -> NSMenu! {
        let menu = buildMenu()
        logMenuRequest(built: menu != nil)
        return menu
    }

    /// Without a menu, macOS shows only a dimmed placeholder row under the "Lynk Key" heading.
    /// Release logs only that failure, with no app (D8).
    private func logMenuRequest(built: Bool) {
        let onMainThread = Thread.isMainThread
        if !built, Self.faults.firstTime(.menuNil) {
            settingsLogger.error("event=menu-nil main=\(onMainThread ? 1 : 0, privacy: .public)")
        }
        #if DEBUG
            settingsLogger.notice(
                "event=menu built=\(built ? 1 : 0, privacy: .public) main=\(onMainThread ? 1 : 0, privacy: .public) app=\(self.clientApp, privacy: .public)"
            )
        #endif
    }

    /// The system draws this menu with plain titles only: one way out of it, and everything else in
    /// Lynk Key's own panel (`MenuBarPanel`).
    private func buildMenu() -> NSMenu? {
        onMain(.menu) { () -> NSMenu in
            let menu = NSMenu()
            menu.autoenablesItems = false
            menu.addItem(
                NSMenuItem(
                    title: String(
                        localized: "Open Lynk…",
                        comment: "Input menu: opens Lynk's panel of switches."),
                    action: #selector(openPanel(_:)), keyEquivalent: ""))
            menu.addItem(
                NSMenuItem(
                    title: String(
                        localized: "Lynk Settings…",
                        comment: "Input menu: opens the Lynk Key app (Settings window)."),
                    action: #selector(openHostApp(_:)), keyEquivalent: ""))
            if UpdateWatch.hasUpdate {
                menu.addItem(
                    NSMenuItem(
                        title: String(
                            localized: "New Version Available…",
                            comment:
                                "Input menu: opens the Lynk Key app, which offers to install it."),
                        action: #selector(openUpdate(_:)), keyEquivalent: ""))
            }
            return menu
        }
    }

    // IMK calls menu actions on the controller with an info dictionary as the argument
    // (kIMKCommandMenuItemName, kIMKCommandClientName); it is not needed here.
    @objc func openPanel(_ sender: Any?) {
        _ = onMain(.refine) { MenuBarPanel.shared.openAtPointer() }
    }

    /// The word is one of the user's own from now on.
    @MainActor
    func learn(_ word: String) {
        let store = SettingsStore.inputMethod
        var new = store.load()
        new.learn(word)
        save(new, to: store)
    }

    private func save(_ new: LynkKeySettings, to store: SettingsStore) {
        store.save(new)
        outsideKey { [self] in
            session.reset(sender: sessionSender)
            apply(new)
        }
    }

    /// "Lynk Settings…": opens the host app, whose main window is Settings (UI.md).
    @objc func openHostApp(_ sender: Any?) {
        _ = onMain(.openHostApp) { HostApp.open(logger: settingsLogger) }
    }

    @objc func openUpdate(_ sender: Any?) {
        _ = onMain(.openHostApp) { UpdateWatch.open() }
    }

    /// Runs `body` on the main actor if already on the main thread; returns nil otherwise
    /// instead of trapping (D18).
    private func onMain<T>(_ site: OffMainSite, _ body: @MainActor () -> T) -> T? {
        guard Self.isOnMain(site) else { return nil }
        nonisolated(unsafe) var result: T?
        MainActor.assumeIsolated { result = body() }
        return result
    }

    // MARK: - Faults of Lynk Key

    /// Faults that can recur on every key or activation, logged once per process (`OnceGate`,
    /// D8). What a client app answers per key is app behaviour and goes to `PerfLog` instead.
    private enum Fault: Hashable, Sendable {
        case offMain(OffMainSite)
        case sourceUnread
        case observeFailed
        case menuNil
    }

    /// Where the controller ran off the main thread. IMK calls it on the main thread and its
    /// observers are delivered on the main queue, so any of these is a broken invariant.
    private enum OffMainSite: String, Sendable {
        case menu
        case openHostApp = "open-host-app"
        case refine
        case frontmostApp = "frontmost-app"
        case settingsChange = "settings-change"
        case settingsReload = "settings-reload"
        case inputSourceChange = "input-source-change"
        case quitRequest = "quit-request"
        case commitSettle = "commit-settle"
        case shortcutWait = "shortcut-wait"
        case terminalKey = "terminal-key"
    }

    /// True on the main thread. Otherwise the caller skips its work (D18), and the first
    /// time per site the fault is logged.
    private static func isOnMain(_ site: OffMainSite) -> Bool {
        if Thread.isMainThread { return true }
        if faults.firstTime(.offMain(site)) {
            settingsLogger.fault("event=off-main site=\(site.rawValue, privacy: .public)")
        }
        return false
    }
}

extension LynkKeyInputController: TypingSessionHost {
    func makeClient(_ sender: Any?) -> TimedClient? {
        (sender as? IMKTextInput).map(TimedClient.init)
    }

    var sessionSender: Any? { client() }

    func after(_ wait: TypingSessionWait, _ body: @escaping () -> Void) {
        let target = WeakController(self)
        let work = MainThreadWork(body)
        DispatchQueue.main.asyncAfter(deadline: .now() + wait.seconds) {
            let site: OffMainSite =
                switch wait {
                case .shortcut: .shortcutWait
                case .commitSettle: .commitSettle
                case .terminalKey: .terminalKey
                }
            guard LynkKeyInputController.isOnMain(site),
                let controller = target.controller
            else { return }
            withExtendedLifetime(controller) { work.body() }
        }
    }

    func note(_ event: StaticString) {
        perf.note(event, app: clientApp)
    }

    func heldKeysTyped(
        _ outcome: InPlaceComposer.Outcome, into client: TimedClient, start: UInt64
    ) {
        _ = record(
            KeyResult(consumed: outcome.consumed, kind: outcome.kind), calls: client.calls,
            start: start, eventTime: ProcessInfo.processInfo.systemUptime)
    }
}

/// `IMKTextInput` as the client of either mode, timing each call of the key for the
/// perf log (D8: call kinds and times only, never the text).
final class TimedClient: MarkedTextClient, InPlaceClient {
    let client: IMKTextInput
    private(set) var calls = ClientCallTimeline()

    init(_ client: IMKTextInput) {
        self.client = client
    }

    func selectedRange() -> NSRange {
        let start = PerfLog.now()
        let signpost = PerfLog.signposter.beginInterval("selectedRange")
        let range = client.selectedRange()
        PerfLog.signposter.endInterval("selectedRange", signpost)
        calls.record(.selectedRange, startNs: start, endNs: PerfLog.now())
        return range
    }

    func selectedRangeAfterReplacement() -> NSRange {
        let start = PerfLog.now()
        let signpost = PerfLog.signposter.beginInterval("selectedRange")
        let range = client.selectedRange()
        PerfLog.signposter.endInterval("selectedRange", signpost)
        calls.record(.probe, startNs: start, endNs: PerfLog.now())
        return range
    }

    /// The fields of Chromium itself take no attributes for marked text and its pages take some
    /// (`validAttributesForMarkedText` in `BridgedContentView` and `RenderWidgetHostViewCocoa`).
    var mayBePage: Bool {
        let attributes: [Any]? = client.validAttributesForMarkedText()
        return attributes?.isEmpty != true
    }

    func text(in range: NSRange) -> String? {
        let start = PerfLog.now()
        let signpost = PerfLog.signposter.beginInterval("attributedSubstring")
        // D18: the header allows nil (no document access); never force-unwrap.
        let attributed: NSAttributedString? = client.attributedSubstring(from: range)
        PerfLog.signposter.endInterval("attributedSubstring", signpost)
        calls.record(.read, startNs: start, endNs: PerfLog.now())
        return attributed?.string
    }

    func setMarkedText(_ text: String, selectionRange: NSRange, replacementRange: NSRange) {
        let start = PerfLog.now()
        let signpost = PerfLog.signposter.beginInterval("setMarkedText")
        client.setMarkedText(
            text, selectionRange: selectionRange, replacementRange: replacementRange)
        PerfLog.signposter.endInterval("setMarkedText", signpost)
        calls.record(.setMarkedText, startNs: start, endNs: PerfLog.now())
    }

    func insertText(_ text: String, replacementRange: NSRange) {
        let start = PerfLog.now()
        let signpost = PerfLog.signposter.beginInterval("insertText")
        client.insertText(text, replacementRange: replacementRange)
        PerfLog.signposter.endInterval("insertText", signpost)
        calls.record(.insertText, startNs: start, endNs: PerfLog.now())
    }

    func pause(_ seconds: TimeInterval) {
        let start = PerfLog.now()
        Thread.sleep(forTimeInterval: seconds)
        calls.notePause(startNs: start, endNs: PerfLog.now())
    }

    var waitClock: TimeInterval { ProcessInfo.processInfo.systemUptime }
}

/// Observes the distributed notification for a change of the selected keyboard input
/// source (`kTISNotifySelectedKeyboardInputSourceChanged`) on the main queue; removes
/// itself when released.
private final class InputSourceObserver {
    private let token: NSObjectProtocol

    init(_ handler: @escaping @Sendable () -> Void) {
        let name = Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)
        token = DistributedNotificationCenter.default().addObserver(
            forName: name, object: nil, queue: .main
        ) { _ in
            handler()
        }
    }

    deinit {
        DistributedNotificationCenter.default().removeObserver(token)
    }
}

/// Weak reference that can cross into the `@Sendable` settings handler. Only
/// dereferenced on the main thread (see `startObservingSettings`).
private final class WeakController: @unchecked Sendable {
    weak var controller: LynkKeyInputController?
    init(_ controller: LynkKeyInputController) { self.controller = controller }
}

/// Work that crosses into a `@Sendable` closure of the main queue and runs only there.
private final class MainThreadWork: @unchecked Sendable {
    let body: () -> Void
    init(_ body: @escaping () -> Void) { self.body = body }
}

extension Notification.Name {
    /// Posted on the main thread just before the process exits at the host app's
    /// request (main.swift).
    static let lynkKeyQuitRequested = Notification.Name("LynkKeyQuitRequested")
    /// Posted on the main thread when IMK activates any controller
    /// (`InputMethodAppDelegate`: a user launch quits only if none was activated).
    static let lynkKeyClientActivated = Notification.Name("LynkKeyClientActivated")
}
