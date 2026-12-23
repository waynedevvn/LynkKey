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
        for new: LynkKeyInputController
    ) {
        close()
        WordMarks.clear()
        controller = new
        var offer = RefineOffer(
            text: request.selection, isSelected: target.isSelected,
            hasService: SettingsStore.inputMethod.load().aiService != nil,
            hasCopied: hasCopiedText)
        // A terminal's line is changed as a whole, and is no place for a letter.
        if case .line = target { offer.replies = false }
        job = Job(
            id: request.id, target: target, text: request, place: place, offer: offer,
            request: AskLine(options: new.askOptions))
        (menu.request, menu.showsMore) = ("", false)
        RefineLink.prepare(for: new)
        showMenu()
    }

    private static func showMenu() {
        guard let job, let offer = job.offer else { return }
        popover.show(
            RefineMenuView(offer: offer, state: menu) { choice in
                switch choice {
                case .action(let action): choose(action)
                case .typed: askTyped()
                case .copied(let job): useCopied(job)
                case .more:
                    menu.showsMore = true
                    showMenu()
                case .addService:
                    let controller = controller
                    close()
                    controller?.openHostApp(nil)
                }
            }, at: job.place, edge: .minX)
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
        popover.close()
        bar?.hide()
        TextShimmer.stop()
        if old.stage == .working { RefineLink.send(.cancel(id: old.id)) }
        if old.applied != nil { WordMarks.clear() }
    }

    /// A click in the app: it ends the menu, but not the bar, whose words can be clicked.
    static func clicked() {
        if let job, job.stage == nil || job.stage == .card { close() }
    }

    /// Return and Esc belong to what is open; any other key ends it and goes to the app.
    static func key(_ route: KeyRoute, keyCode: UInt16) -> Bool {
        guard let job else { return false }
        if job.stage == nil, typing(route, keyCode) { return true }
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
        case _ where KeyRouter.isReturn(keyCode, route) && offer.words == 0: return true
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

    /// The copied text is read only now. macOS may ask the user first, so the main thread, which
    /// the app being typed in waits for, does not wait here.
    private static func useCopied(_ copiedJob: RefineMenuView.CopiedJob) {
        guard let id = job?.id, let note = job?.request.finished() else { return }
        popover.close()
        show(.working)
        DispatchQueue.global(qos: .userInitiated).async {
            let copied = NSPasteboard.general.string(forType: .string)?
                .trimmingCharacters(in: .whitespacesAndNewlines).prefix(4_000)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard job?.id == id else { return }
                    guard let copied, !copied.isEmpty else {
                        return show(.notice("There is no copied text"))
                    }
                    let text = String(copied)
                    switch copiedJob {
                    case .reply: return choose(.reply(to: text, note: note))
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
        }
    }

    private static func choose(_ action: RefineAction) {
        guard var new = job, let controller else { return }
        popover.close()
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
            popover.show(ReaderCardView(view: view), at: place, edge: .minY)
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
            }, at: place, edge: .minY)
    }

    private static func replace(with text: String, _ changes: [Mistake]) {
        guard var new = job, let controller else { return }
        TextShimmer.stop()
        var done = false
        controller.edit { client in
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
            show(.written)
            return closeSoon(new.id)
        }
        mark()
        show(.shown(changes: changes.count, original: false))
        if new.action == .correct, changes.isEmpty { closeSoon(new.id) }
    }

    /// Nothing was wrong: the news needs no answer.
    private static func closeSoon(_ id: UUID) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            MainActor.assumeIsolated { if job?.id == id { close() } }
        }
    }

    static func failed(_ id: UUID, _ problem: RefineProblem) {
        guard job?.id == id else { return }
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
        let view = ResultBarView(action: job.action, stage: stage) {
            act($0)
        }
        let bar = bar ?? FloatingPanel(view)
        self.bar = bar
        bar.show(view, above: job.place)
    }
}
