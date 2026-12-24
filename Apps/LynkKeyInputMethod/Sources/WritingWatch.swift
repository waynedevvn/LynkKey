import AppKit
import LynkKeyInputMethodCore
import LynkKeyShared

/// Asks the helper about the text when the user pauses, and shows what comes back (D46). A key
/// ends all of it at once, so typing always goes first.
@MainActor
enum WritingWatch {
    /// How long without a key counts as a pause, in seconds.
    private static let pause: TimeInterval = 0.6

    /// How long a hint stays when nothing happens, in seconds.
    private static let life: TimeInterval = 10

    /// The text asked about; its ID is the only one whose answers count.
    private struct Asked {
        let id: UUID
        let selection: RefineSelection
        let place: CGRect
        /// Those the app does not tell the places of.
        var unplaced: [Mistake] = []
        var suggestion: String?
        /// Of the whole text.
        var versions: [String] = []
        /// The one Tab takes.
        var chosen = 0
    }

    private weak static var controller: LynkKeyInputController?
    private static var asked: Asked?
    private static var panel: FloatingPanel<WritingHintView>?
    private static var versionsPanel: FloatingPanel<VersionsView>?
    private static var question: FloatingPanel<ChatQuestionView>?
    /// Apps the question was shown in and got no answer: not again until the next launch.
    private static var askedApps: Set<String> = []
    private static var rest = HintRest()
    /// Tells the latest pause from the timers of older ones.
    private static var generation = 0

    /// After a key: waits for a pause.
    static func wait(for new: LynkKeyInputController) {
        stop()
        controller = new
        let number = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + pause) {
            MainActor.assumeIsolated {
                guard number == generation else { return }
                controller?.checkWriting { number == generation }
            }
        }
    }

    static func stop(for old: LynkKeyInputController) {
        if controller === old { stop() }
    }

    static func stop() {
        generation += 1
        guard let old = asked else { return }
        asked = nil
        GlobalShortcuts.release()
        panel?.hide(atOnce: true)
        versionsPanel?.hide(atOnce: true)
        question?.hide(atOnce: true)
        RefineLink.send(.cancel(id: old.id))
    }

    /// Whether the user wants suggestions for `text` (`HintRest`).
    static func allows(_ text: String) -> Bool { rest.allows(text) }

    static func sent() { rest.sent() }

    /// Esc: no more suggestions for this message, those under way included.
    ///
    /// - Returns: whether something was shown, so that the key was meant for it.
    static func refuse() -> Bool {
        guard let asked else { return false }
        let isShown =
            !asked.versions.isEmpty || asked.suggestion != nil || question?.isShown == true
        rest.refuse(asked.selection.text)
        stop()
        return isShown
    }

    static func ask(
        _ help: WritingHelp, _ request: RefineRequest, _ selection: RefineSelection,
        at place: CGRect
    ) {
        guard let controller else { return }
        asked = Asked(id: request.id, selection: selection, place: place)
        RefineLink.open(.check(request, help), for: controller)
    }

    /// The words are underlined; one is written out only when the app does not tell where they are.
    static func found(_ mistakes: [Mistake], for id: UUID) {
        guard let asked, asked.id == id, let controller else { return }
        self.asked?.unplaced = WordMarks.set(
            mistakes, in: asked.selection.range, caret: asked.selection.caret, applied: false,
            for: controller)
        show()
    }

    static func suggest(_ text: String, for id: UUID) {
        guard asked?.id == id, !text.isEmpty, isStillThere(id) else { return }
        asked?.suggestion = text
        show()
        // The versions may be shown already, with the same keys.
        GlobalShortcuts.hold([.tab, .escape])
        checkLater(id)
    }

    /// What is suggested goes with the text it is about: a message can be sent, or a field emptied,
    /// in ways no key or click tells. Ends the suggestions when that text is gone.
    private static func isStillThere(_ id: UUID) -> Bool {
        guard let asked, asked.id == id else { return false }
        if controller?.stands(asked.selection) == true { return true }
        stop()
        return false
    }

    /// How often that is asked while something is shown, in seconds.
    private static let checkTime: TimeInterval = 0.8

    private static func checkLater(_ id: UUID) {
        DispatchQueue.main.asyncAfter(deadline: .now() + checkTime) {
            MainActor.assumeIsolated { if isStillThere(id) { checkLater(id) } }
        }
    }

    static func offer(_ versions: [String], for id: UUID) {
        guard let asked, asked.id == id, !versions.isEmpty, isStillThere(id) else { return }
        self.asked?.versions = versions
        panel?.hide(atOnce: true)
        showVersions()
        GlobalShortcuts.hold([.tab, .escape, .up, .down])
        stopLater(asked.id, after: versionsLife)
        checkLater(asked.id)
    }

    /// ↑ or ↓: another version is the one to take, and Return takes it too. Until then Return
    /// sends the message as it stands.
    static func choose(_ step: Int) {
        guard let count = asked?.versions.count, count > 0, let old = asked?.chosen else { return }
        asked?.chosen = min(max(old + step, 0), count - 1)
        showVersions()
        GlobalShortcuts.hold([.tab, .escape, .up, .down, .enter])
    }

    private static func showVersions() {
        guard let asked else { return }
        let view = VersionsView(versions: asked.versions, chosen: asked.chosen, act: act)
        let panel = versionsPanel ?? FloatingPanel(view)
        versionsPanel = panel
        panel.show(
            view,
            at: CGPoint(
                x: asked.place.minX - VersionsView.margin,
                y: asked.place.minY + VersionsView.margin - 6),
            lineHeight: asked.place.height - 2 * VersionsView.margin + 12)
    }

    private static func act(_ act: VersionsView.Act) {
        guard let asked, let controller else { return }
        switch act {
        case .choose(let version):
            stop()
            rest.take(version)
            controller.use(version, for: asked.selection)
        case .skip: _ = refuse()
        case .turnOff:
            stop()
            MenuBarPanel.shared.turnChatsOff()
        }
    }

    /// Asks once whether the service may read in this chat app by itself.
    static func askAboutChat(in app: String, _ service: String) {
        guard let asked, askedApps.insert(app).inserted, let controller else { return }
        let name =
            NSRunningApplication.runningApplications(withBundleIdentifier: app).first?.localizedName
            ?? app
        let view = ChatQuestionView(app: name, service: service) { isAllowed in
            stop()
            controller.letServiceRead(isAllowed, in: app)
            if isAllowed { wait(for: controller) }
        }
        let panel = question ?? FloatingPanel(view)
        question = panel
        panel.show(
            view,
            at: CGPoint(
                x: asked.place.minX - VersionsView.margin,
                y: asked.place.minY + VersionsView.margin - 6),
            lineHeight: asked.place.height - 2 * VersionsView.margin + 12)
        GlobalShortcuts.hold([.escape])
        stopLater(asked.id, after: versionsLife)
    }

    /// Time to read three sentences, in seconds.
    private static let versionsLife: TimeInterval = 20

    private static func stopLater(_ id: UUID, after life: TimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + life) {
            MainActor.assumeIsolated { if asked?.id == id { stop() } }
        }
    }

    /// The words shown and where they go, once; nil when none are shown. `isWhole` when they take
    /// the place of the whole text.
    static func takeSuggestion() -> (text: String, selection: RefineSelection, isWhole: Bool)? {
        guard let asked else { return nil }
        let version = asked.versions.isEmpty ? nil : asked.versions[asked.chosen]
        guard let text = version ?? asked.suggestion else { return nil }
        stop()
        if !asked.versions.isEmpty { rest.take(text) }
        return (text, asked.selection, !asked.versions.isEmpty)
    }

    /// Tab, held while something is suggested.
    static func take() {
        guard let controller, let next = takeSuggestion() else { return }
        if next.isWhole {
            controller.use(next.text, for: next.selection)
        } else {
            controller.add(next.text, to: next.selection)
        }
    }

    private static func show() {
        guard let asked, asked.versions.isEmpty else { return }
        let view = WritingHintView(
            mistake: asked.unplaced.first, others: max(0, asked.unplaced.count - 1),
            suggestion: asked.suggestion
        ) { open() }
        guard !asked.unplaced.isEmpty || asked.suggestion != nil else {
            panel?.hide(atOnce: true)
            return
        }
        let panel = panel ?? FloatingPanel(view)
        self.panel = panel
        panel.show(
            view, at: CGPoint(x: asked.place.minX - 4, y: asked.place.minY - 2),
            lineHeight: asked.place.height)
        let id = asked.id
        DispatchQueue.main.asyncAfter(deadline: .now() + life) {
            MainActor.assumeIsolated {
                if self.asked?.id == id, self.asked?.versions.isEmpty == true { stop() }
            }
        }
    }

    /// The mistake was clicked: the same choices as for an underlined word.
    private static func open() {
        guard let place = asked?.place else { return }
        stop()
        WordMarks.showFirst(at: place)
    }
}
