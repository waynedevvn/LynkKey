import AppKit
import LynkKeyInputMethodCore
import LynkKeyShared

/// One use of the AI on a piece of text (D46), in the steps of the system's Writing Tools: a menu
/// that points at the text, then the new text in its place, under a bar that can take it back.
@MainActor
enum RefineFlow {
    enum Target {
        case document(RefineSelection)
        /// The line typed in a terminal, whose text no input method can read (D43).
        case line(String)

        var range: NSRange? {
            if case .document(let selection) = self { selection.range } else { nil }
        }

        /// The app keeps the selected text to itself.
        var isUnseen: Bool { if case .document(.unseen) = self { true } else { false } }

        var isSelected: Bool {
            if case .document(let selection) = self { selection.isSelected } else { false }
        }
    }

    private struct Job {
        var id: UUID
        let target: Target
        var text: RefineRequest
        let place: CGRect
        var action: RefineAction?
        var stage: ResultBarView.Stage?
        var applied: AppliedText?
        /// In a terminal: the line that stands there and the one that does not.
        var line: (current: String, other: String)?
        var changes: [Mistake] = []
        /// The user was asked for ⌘C, which is no reason to close.
        var waitsForCopy = false
        /// The new text went into an app that does not show it.
        var isUnseen = false
        var offer: RefineOffer?
        var request = AskLine(options: nil)
    }

    private weak static var controller: LynkKeyInputController?
    private static var job: Job?
    private static let popover = AnchoredPopover()
    private static var bar: FloatingPanel<ResultBarView>?
    private static let menu = RefineMenuView.State()

    static var isOpen: Bool { job != nil }

    static func open(
        _ target: Target, _ request: RefineRequest, at place: CGRect,
        for new: LynkKeyInputController, replies: Bool = false
    ) {
        close()
        WordMarks.clear()
        controller = new
        var offer = RefineOffer(
            text: request.selection, isSelected: target.isSelected,
            hasService: SettingsStore.inputMethod.load().aiService != nil,
            hasCopied: hasCopiedText,
            isChat: ChatApps.contains(request.app) || HiddenText.mayBe(in: request.app))
        // A terminal's line is changed as a whole, and is no place for a letter.
        if case .line = target { offer.replies = false }
        job = Job(
            id: request.id, target: target, text: request, place: place, offer: offer,
            request: AskLine(options: new.askOptions))
        (menu.request, menu.showsMore) = ("", false)
        if replies { return choose(.replyHere(note: "")) }
        RefineLink.prepare(for: new)
        showMenu()
    }

    private static func showMenu() {
        guard let job, let offer = job.offer else { return }
        popover.show(
            RefineMenuView(offer: offer, state: menu) { choice in
                switch choice {
                case .action(.replyHere):
                    choose(.replyHere(note: RefineFlow.job?.request.finished() ?? ""))
                case .action(let action): choose(action)
                case .typed: askTyped()
                case .copied(let job): useCopied(job)
                case .more:
                    menu.showsMore = true
                    showMenu()
                case .addService:
                    let controller = controller
                    close()
                    SettingsStore.inputMethod.askToAddService()
                    controller?.openHostApp(nil)
                }
            }, at: job.place)
        guard !hasKeys else { return }
        // Set first: the app loses its field within the call.
        hasKeys = true
        let given = popover.takeKeys(menuKey) {
            // A click in the app, or another app: the menu is done with. Not when it closes itself.
            if hasKeys, RefineFlow.job?.stage == nil { close() }
        }
        // Without the keyboard the app keeps its field, and leaving it closes the menu as usual.
        if !given { hasKeys = false }
        settingsLogger.notice("event=menu-keys given=\(given ? 1 : 0, privacy: .public)")
    }

    /// The menu has the keyboard, so the app has left its field, which is no reason to close.
    private(set) static var hasKeys = false {
        didSet {
            guard oldValue, !hasKeys else { return }
            // The app's field comes back a moment later, and must not end the job either.
            returnsKeys = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                MainActor.assumeIsolated { returnsKeys = false }
            }
        }
    }
    private(set) static var returnsKeys = false

    private static func menuKey(_ event: NSEvent) {
        let route = KeyRouter.route(
            keyCode: event.keyCode, modifiers: event.modifierFlags, characters: event.characters)
        guard let job, job.stage == nil else { return }
        if typing(route, event.keyCode) { return }
        if KeyRouter.isReturn(event.keyCode, route), let first = job.offer?.first.first {
            choose(first)
        } else if event.keyCode == KeyRouter.keyEscape {
            close()
        }
    }

    private static func closeMenu() {
        hasKeys = false
        popover.close()
    }

    /// The menu on the text the user copies, or has copied since the mouse selected it, to put
    /// the answer over the selection. Lynk Key cannot press ⌘C: that takes the permission to
    /// control the Mac (N4).
    static func openCopied(
        _ request: RefineRequest, hasButton: Bool, at place: CGRect,
        for new: LynkKeyInputController
    ) {
        // Only the button tells when the text was selected: what was copied before is something else.
        if hasButton, NSPasteboard.general.changeCount != SelectionButton.copies {
            return readCopied { open(copied: $0, request, at: place, for: new) }
        }
        notice("Press ⌘C to work on this text", at: place)
        guard let id = job?.id else { return }
        job?.waitsForCopy = true
        show(.hint("Press ⌘C to work on this text"))
        waitForCopy(id, NSPasteboard.general.changeCount, until: .now() + 20) {
            open(copied: $0, request, at: place, for: new)
        }
    }

    private static func waitForCopy(
        _ id: UUID, _ copies: Int, until end: DispatchTime,
        _ use: @escaping @MainActor (Copied) -> Void
    ) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            MainActor.assumeIsolated {
                guard job?.id == id, .now() < end else {
                    if job?.id == id { close() }
                    return
                }
                guard NSPasteboard.general.changeCount != copies else {
                    return waitForCopy(id, copies, until: end, use)
                }
                readCopied { if job?.id == id { use($0) } }
            }
        }
    }

    private static func open(
        copied: Copied, _ request: RefineRequest, at place: CGRect, for new: LynkKeyInputController
    ) {
        // The user may have gone elsewhere while macOS asked.
        guard new.isInUse else { return close() }
        guard case .text(let text) = copied else { return say(copied, at: place) }
        var request = request
        request.selection = text
        open(.document(.unseen), request, at: place, for: new)
    }

    private enum Copied {
        case text(String)
        case none, tooLong
    }

    /// macOS may ask the user first, so the main thread, which the app being typed in waits for,
    /// does not wait here. What a password manager copies is not read.
    private static func readCopied(_ use: @escaping @MainActor (Copied) -> Void) {
        guard hasCopiedText else { return use(.none) }
        DispatchQueue.global(qos: .userInitiated).async {
            let text = (NSPasteboard.general.string(forType: .string) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            // Never cut: the answer goes over all of it.
            let copied: Copied =
                text.isEmpty
                ? .none : text.count > RefineSelection.textLimit ? .tooLong : .text(text)
            DispatchQueue.main.async { MainActor.assumeIsolated { use(copied) } }
        }
    }

    private static func say(_ copied: Copied, at place: CGRect) {
        if case .tooLong = copied {
            notice("This text is too long", at: place)
        } else {
            notice("There is no copied text", at: place)
        }
    }

    static func notice(_ text: LocalizedStringResource, at place: CGRect) {
        close()
        let request = RefineRequest(id: UUID(), app: "", before: "", selection: "", after: "")
        job = Job(id: request.id, target: .line(""), text: request, place: place)
        show(.notice(text))
    }

    /// Ends it, leaving the text as it is.
    static func close() {
        guard let old = job else { return }
        job = nil
        closeMenu()
        bar?.hide()
        TextShimmer.stop()
        if old.stage == .working { RefineLink.send(.cancel(id: old.id)) }
        if old.applied != nil { WordMarks.clear() }
    }

    /// A click in the app ends it, unless words of the new text are marked, which can be clicked.
    static func clicked() {
        guard let job, job.stage != .working, !job.waitsForCopy, job.changes.isEmpty else { return }
        close()
    }

    /// Return and Esc belong to what is open; any other key ends it and goes to the app.
    static func key(_ route: KeyRoute, keyCode: UInt16) -> Bool {
        guard let job else { return false }
        if job.stage == nil, typing(route, keyCode) { return true }
        if job.waitsForCopy, route == .ignore, keyCode != KeyRouter.keyEscape { return false }
        switch (KeyRouter.isReturn(keyCode, route), keyCode == KeyRouter.keyEscape, job.stage) {
        case (true, _, nil): choose(job.offer?.first.first ?? .correct)
        case (true, _, .working): break
        case (true, _, _): close()
        case (_, true, .shown): revert()
        case (_, true, _): close()
        default:
            close()
            return false
        }
        return true
    }

    /// Keys that go to the request line of the open menu.
    private static func typing(_ route: KeyRoute, _ keyCode: UInt16) -> Bool {
        guard let offer = job?.offer, offer.takesRequest else { return false }
        let isEmpty = menu.request.isEmpty
        switch route {
        case .character(let key): job?.request.type(key)
        case .backspace where !isEmpty: job?.request.backspace()
        case _ where KeyRouter.isReturn(keyCode, route) && !isEmpty:
            askTyped()
            return true
        // An empty line has nothing to correct.
        case _ where KeyRouter.isReturn(keyCode, route) && offer.first.isEmpty: return true
        case _ where keyCode == KeyRouter.keyEscape && !isEmpty: job?.request.clear()
        default: return false
        }
        menu.request = job?.request.text ?? ""
        return true
    }

    // MARK: - Steps

    private static func askTyped() {
        guard let request = job?.request.finished(), !request.isEmpty else { return }
        choose(.ask(request))
    }

    /// The types alone tell, which macOS lets any app see. What a password manager copies is left
    /// alone.
    private static var hasCopiedText: Bool {
        let types = NSPasteboard.general.types ?? []
        return types.contains(.string)
            && !types.contains(.init("org.nspasteboard.ConcealedType"))
    }

    /// The copied text is read only now.
    private static func useCopied(_ copiedJob: RefineMenuView.CopiedJob) {
        guard let id = job?.id, let note = job?.request.finished() else { return }
        closeMenu()
        show(.working)
        readCopied { copied in
            guard job?.id == id, let place = job?.place else { return }
            guard case .text(let text) = copied else { return say(copied, at: place) }
            switch copiedJob {
            case .reply: choose(.reply(to: text, note: note))
            case .correct:
                job?.text.selection = text
                choose(.correct)
            case .clarify:
                job?.text.selection = text
                choose(.clarify)
            case .translate:
                job?.text.selection = text
                choose(.defaultTranslation(of: text))
            }
        }
    }

    private static func choose(_ action: RefineAction) {
        guard var new = job, let controller else { return }
        closeMenu()
        new.action = action
        new.id = UUID()
        new.stage = .working
        job = new
        var request = new.text
        request.id = new.id
        show(.working)
        if action.replaces, let range = new.applied?.range ?? new.target.range {
            TextShimmer.wait(
                controller.textWords(range), lines: controller.textLines(range))
        }
        RefineLink.open(.refine(request, action), for: controller)
    }

    static func answer(_ id: UUID, _ text: String, _ changes: [Mistake]) {
        guard let action = job?.action, job?.id == id else { return }
        if action.replaces { return replace(with: text, changes) }
        bar?.hide()
        guard let place = job?.place else { return }
        if action == .readerView, let view = ReaderView(text) {
            job?.stage = .card
            popover.show(ReaderCardView(view: view), at: place)
            return
        }
        if case .replyHere = action, let choices = ReplyChoices(text) {
            job?.stage = .card
            popover.show(
                ReplyChoicesView(choices: choices) {
                    popover.close()
                    replace(with: $0, [])
                }, at: place)
            return
        }
        let words = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " \t-•*\"“”.")) }
            .filter { !$0.isEmpty && $0 != job?.text.selection }
        guard action == .otherWords, !words.isEmpty else { return show(.failed(.failed)) }
        job?.stage = .card
        popover.show(
            OtherWordsView(words: Array(words.prefix(5))) {
                popover.close()
                replace(with: $0, [])
            }, at: place)
    }

    private static func replace(with text: String, _ changes: [Mistake]) {
        guard var new = job, let controller else { return }
        TextShimmer.stop()
        // A page may draw its own text (Google Docs) and drop or empty what is replaced for it, while
        // telling the input method that all went well. Pasting is what every page does right.
        let isPage = HiddenText.mayBe(in: new.text.app) && !controller.pageShowsText
        if new.target.isUnseen || (new.target.isSelected && isPage) {
            if text != new.text.selection { return offerPaste(text) }
            return show(.shown(changes: 0, original: false))
        }
        var done = false
        var caret: NSRange?
        controller.edit { client in
            caret = client.selectedRange()
            switch new.target {
            case .document(let selection):
                if let applied = new.applied {
                    // Asked again: the text there is the last answer.
                    done = selection.replace(applied, with: text, in: client)
                } else {
                    done = selection.replace(with: text, in: client)
                }
                guard done else { break }
                let applied = AppliedText(selection, new: text)
                // An app that does not show the text cannot give it back either.
                let isSeen = !selection.text.isEmpty || applied.stands(in: client)
                new.applied = isSeen ? applied : nil
                new.isUnseen = !isSeen
            case .line(let line):
                done = controller.replaceLine(new.line?.current ?? line, with: text, client)
                if done { new.line = (text, line) }
            }
        }
        guard done else {
            TextShimmer.stop()
            show(.notice("The text has changed"))
            return
        }
        new.changes = changes
        job = new
        if let range = new.applied?.range {
            TextShimmer.reveal(
                controller.textWords(range), lines: controller.textLines(range),
                changes: changes.map { NSRange(location: $0.location, length: $0.length) })
        } else {
            TextShimmer.stop()
        }
        guard !new.isUnseen else {
            show(.working)
            return checkTaken(text, at: caret, new.id, controller)
        }
        mark()
        show(.shown(changes: changes.count, original: false))
    }

    /// A moment after `text` was typed at `caret` into an app that does not show it: the caret moved
    /// by just that much, or the app dropped the text. Anywhere else, the user has gone on.
    private static func checkTaken(
        _ text: String, at caret: NSRange?, _ id: UUID, _ controller: LynkKeyInputController
    ) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            MainActor.assumeIsolated {
                guard job?.id == id, let caret else { return }
                var now: NSRange?
                controller.edit { now = $0.selectedRange() }
                if now == caret { return offerPaste(text) }
                guard now?.location == caret.location + text.utf16.count else { return close() }
                show(.written)
            }
        }
    }

    private static func offerPaste(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        show(.hint("Ready. Press ⌘V to replace"))
    }

    /// Closes the bar once its time is over; the user may need it while the pointer is on it.
    private static func closeLater() {
        shown += 1
        guard let job, !job.waitsForCopy, let life = job.stage?.life(after: job.action) else {
            return
        }
        let number = shown
        DispatchQueue.main.asyncAfter(deadline: .now() + life) {
            MainActor.assumeIsolated { if number == shown { close() } }
        }
    }

    /// Tells the latest wait to close from older ones.
    private static var shown = 0

    static func failed(_ id: UUID, _ problem: RefineProblem) {
        guard job?.id == id else { return }
        // The helper shows what to do.
        if problem == .needsPermission { return close() }
        TextShimmer.stop()
        show(.failed(problem))
    }

    private static func act(_ act: ResultBarView.Act) {
        switch act {
        case .close: close()
        case .swap: swap()
        case .change(let action):
            // Of the text there now; the user's own stays the one to go back to.
            guard let current = job?.applied?.current ?? job?.line?.current else { return }
            job?.text.selection = current
            choose(action)
        case .again:
            if case .shown(_, original: true)? = job?.stage { swap() }
            if let action = job?.action { choose(action) }
        }
    }

    private static func revert() {
        if case .shown(_, original: false)? = job?.stage { swap() }
        close()
    }

    /// Exchanges the new text and the user's own.
    private static func swap() {
        guard var new = job, let controller, case .shown(let changes, let original)? = new.stage
        else { return }
        var done = false
        controller.edit { client in
            if var applied = new.applied {
                done = applied.swap(in: client)
                new.applied = applied
            } else if let line = new.line {
                done = controller.replaceLine(line.current, with: line.other, client)
                new.line = (line.other, line.current)
            }
        }
        guard done else {
            show(.notice("The text has changed"))
            return
        }
        job = new
        if original { mark() } else { WordMarks.clear() }
        show(.shown(changes: changes, original: !original))
    }

    /// The user took back one word, which made the text longer by `shift`.
    static func tookBack(_ shift: Int, client: some InPlaceClient) {
        guard job?.applied != nil, case .shown(let changes, _)? = job?.stage else { return }
        job?.applied?.reread(shift, in: client)
        // Marks of the old places would be wrong when the original is shown and left again.
        job?.changes = []
        show(.shown(changes: max(0, changes - 1), original: false))
    }

    private static func mark() {
        guard let job, let applied = job.applied, let controller, !job.changes.isEmpty else {
            return
        }
        WordMarks.set(job.changes, in: applied.range, caret: nil, applied: true, for: controller)
    }

    private static func show(_ stage: ResultBarView.Stage) {
        guard let job else { return }
        self.job?.stage = stage
        let view = ResultBarView(action: job.action, stage: stage) { isOver in
            if isOver { shown += 1 } else { closeLater() }
        } act: {
            act($0)
        }
        let bar = bar ?? FloatingPanel(view)
        self.bar = bar
        bar.show(view, by: job.place, margin: ResultBarView.margin)
        closeLater()
    }
}
