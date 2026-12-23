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
    private static let life: TimeInterval = 120

    /// The text asked about; its ID is the only one whose answers count.
    private struct Asked {
        let id: UUID
        let selection: RefineSelection
        let place: CGRect
        /// Those the app does not tell the places of.
        var unplaced: [Mistake] = []
        var suggestion: String?
    }

    private weak static var controller: LynkKeyInputController?
    private static var asked: Asked?
    private static var panel: FloatingPanel<WritingHintView>?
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
        panel?.hide(atOnce: true)
        RefineLink.send(.cancel(id: old.id))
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
        // Nothing comes back for that long: the hint has been seen.
        let number = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + life) {
            MainActor.assumeIsolated { if number == generation { stop() } }
        }
    }

    static func suggest(_ text: String, for id: UUID) {
        guard asked?.id == id, !text.isEmpty else { return }
        asked?.suggestion = text
        show()
    }

    /// The words shown and where they go, once; nil when none are shown.
    static func takeSuggestion() -> (text: String, selection: RefineSelection)? {
        guard let asked, let text = asked.suggestion else { return nil }
        stop()
        return (text, asked.selection)
    }

    private static func show() {
        guard let asked else { return }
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
    }

    /// The mistake was clicked: the same choices as for an underlined word.
    private static func open() {
        guard let place = asked?.place else { return }
        stop()
        WordMarks.showFirst(at: place)
    }
}
