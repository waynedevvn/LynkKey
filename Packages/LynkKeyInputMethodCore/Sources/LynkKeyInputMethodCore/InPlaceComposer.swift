import Foundation
import LynkKeyEngine

/// In-place mode (D11): the word being typed is replaced in the document with one
/// `insertText(_:replacementRange:)` per key, at the position `selectedRange` gives.
///
/// Which key asks the client what is set by N3 and tabled in `docs/internal/Architecture.md`,
/// "Vị trí thay chữ". A field that ignores `replacementRange` gets the same calls as any
/// field (D43).
public struct InPlaceComposer {
    /// D20 on (`LynkKeySettings.addMarksToTypedWords`). Set from the shared settings at
    /// activation and on change, never read per key from the store.
    public var addMarksEnabled = true

    public init() {}

    /// What precedes the caret while the engine has no word; a D20 read costs two client
    /// calls, so it is skipped when the answer is already known.
    enum Before: Equatable {
        /// Anything: start of a session, after a reset, after Backspace or Return/Tab.
        case unknown
        /// Not a letter: the last key was a word-ending character typed here, or a D20 read
        /// just found no word.
        case noWord
    }

    var tracker = CursorTracker()
    var before = Before.unknown
    /// Reads in a row that got no position or no text (D20, "Phạm vi").
    private var failedReads = 0
    /// Failed reads in a row after which nothing is read until the next `activate` (N3).
    /// One is not enough: an app may fail once and give text again.
    static let failedReadLimit = 2
    var readUnavailable: Bool { failedReads >= Self.failedReadLimit }

    mutating func readFailed() { failedReads += 1 }
    mutating func readGaveText() { failedReads = 0 }

    /// The current word was already checked against the app's text (D11), and no key the app kept to
    /// itself can have come since (`unseenKeyPause`).
    var checkedLockedWord = false
    /// Such a pause came in the current word, and the text was not read since (`unseenEndOfLongWord`).
    var pausedInWord = false
    /// Between two keys of one word, long enough for a Return the app did not pass on: Discord runs
    /// ⇧Return itself. In seconds.
    static let unseenKeyPause: TimeInterval = 0.25
    /// Time of the previous key or click on this client (`NSEvent.timestamp`, seconds).
    var lastEventTime: TimeInterval?
    /// The read `replace` made at the app's answer this key, reused by the D11 re-sync so a
    /// key reads at most once (N3). `text` is nil when the client gave none.
    var lateRead: (location: Int, text: String?)?
    /// This key's D20 read proved the app late (`answerForRead`): its selection is the
    /// followed caret, not the app's answer, and no answer on time (`replace`).
    var readProvedLate = false

    /// The previous key was a ⌫ the app deletes itself, deleting text the tracker knows:
    /// where the caret was before it (`CursorTracker.caretBeforeDeletion`).
    var caretBeforeLastDeletion: Int?
    /// The previous key overtyped a selection and went to the app (`passOverSelection`).
    var overtypeNotApplied: KeyNotApplied?
    /// The previous key moved the caret or the selection and went to the app
    /// (`KeyRoute.movesCaret`): the run of such keys it ends.
    var moveNotApplied: KeyNotApplied?
    /// `moveNotApplied` when this key began: a move key adds itself to that run.
    var keyMoveRun: KeyNotApplied?
    /// A shortcut went to the app and no answer anchored the caret since (`prepareToTypeAtCaret`).
    var shortcutSinceAnswer = false
    /// The units Lynk Key typed at the caret since the app's last `selectedRange` answer, with no
    /// other edit since (`keysTypedSinceAnswer`); `keyTypedSinceAnswer`: the same when this key began.
    var typedSinceAnswer: [UInt16] = []
    var keyTypedSinceAnswer: [UInt16] = []
    /// The last keys of the current word, each typed at the caret right after the one before
    /// (`UnseenWordEnd`); `keyKeysAtCaret`: the same when this key began.
    var keysAtCaret: [UnseenWordEnd.KeyAtCaret] = []
    var keyKeysAtCaret: [UnseenWordEnd.KeyAtCaret] = []
    /// The word after an unseen word end that this key's replacement began (`UnseenWordEnd`).
    var keyWordAfterUnseenEnd: UnseenWordEnd?
    /// The answer of this key's D11 locked-word check, reused by its replacement (N3).
    var lockedCheckSelection: NSRange?
    /// Set for the current key's first `selectedRange` (`askSelection`): a key the app may
    /// not have applied yet.
    var armedBackspaceWait: KeyNotApplied?
    /// A wait for a key that changes the answer (⌫, a key over a selection) ran out with the
    /// same answer at every ask, so no key on this client waits until the next activation
    /// (N3 "Chỉ chờ khi có ích").
    var answersStillWhileWaiting = false
    /// A commit request waits for `endWordOnCommit` (`commitRequested`).
    var commitPending = false

    var keyWait: BackspaceWait?
    /// This key's answer was a replacement still being applied (`currentAnswer`).
    var answeredMidReplacement = false

    var keyHeld = HeldCheck()

    /// How this client applies a replacement range; learnt until the next activation.
    var field = FieldReplacement()
    /// The last raw `selectedRange` answer of this key, before any replacement.
    var keyAnswer: NSRange?
    /// What the probe after this key's replacement showed; nil: no probe.
    var keyProbe: FieldReplacement.Evidence?
    /// A key that only added text at the caret was sent as a replacement to probe the field
    /// (`probeFieldEarly`); once per activation.
    var probedEarly = false

    var produced: ProducedWord?
    /// The produced word the current key may compare with (a key right after the one ⌫).
    var keyProduced: [Unicode.Scalar]?
    /// A key of the current word undid a mark by a double key (D26): the length of the word
    /// right after it, the last letter being the key's. While that letter is shown, the word
    /// is not remembered as `produced`; a ⌫ that deletes it releases the engine's lock and
    /// clears this.
    var undidMarkLetters: Int?
    /// The word `seedWord` read for the current key (to tell a double key on it, D26).
    var keySeededWord: [Unicode.Scalar]?

    var restoredDouble: RestoredDouble?
    /// The released `restoredDouble` the current key may apply to.
    var keyRestoredDouble: RestoredDouble?

    var restoredWord: RestoredWord?
    /// The `restoredWord` whose deleted letter the current key types again.
    var keyRestoredWord: RestoredWord?

    var firstRetypedKey: FirstRetypedKey?
    /// The `firstRetypedKey` whose next deleted letter the current key types again.
    var keyFirstRetypedKey: FirstRetypedKey?
    /// The word as the app shows it while the engine lets every key in unchanged (D33, D20
    /// exception (b)); nil when not known.
    var passThroughWord: [Unicode.Scalar]?
    static let passThroughWordLimit = 64

    /// UTF-16 units read before the caret: the longest word the engine tracks (D33) is at
    /// most 13 scalars decomposed, and one more shows whether the word goes on past the read.
    static let readLength = 16

    /// A key less than this after the previous key or click came in a burst. In a burst the
    /// D11 re-sync needs an answer that shows every key typed since the previous one
    /// (`showsKeysTypedSinceAnswer`); the D20 read and the late-answer proof need no pause.
    static let settleInterval: TimeInterval = 0.05

    #if DEBUG
        /// The word the last `seedWord` seeded.
        var lastSeededWord: [Unicode.Scalar] = []
        /// An engine that never read the text, fed the keys of the seeded word:
        /// `Outcome.seedDiffers` compares the real engine with `shadowPrefix` + its word.
        var shadow: VietEngine?
        var shadowPrefix: [Unicode.Scalar] = []
        var pendingShadow: VietEngine?
    #endif

    // MARK: - Session events

    /// Forget the word without restoring it (D4) and what precedes the caret.
    public mutating func reset(engine: inout VietEngine) {
        engine.reset()
        tracker.invalidate()
        typedSinceAnswer = []
        before = .unknown
        checkedLockedWord = false
        produced = nil
        restoredDouble = nil
        restoredWord = nil
        firstRetypedKey = nil
        passThroughWord = nil
        undidMarkLetters = nil
        caretBeforeLastDeletion = nil
        overtypeNotApplied = nil
        moveNotApplied = nil
        commitPending = false
    }

    /// A click (or any non-key event that moves the caret) at `time`.
    public mutating func noteEvent(at time: TimeInterval?) {
        if let time { lastEventTime = time }
        caretBeforeLastDeletion = nil  // the click came between the ⌫ and the next key
        restoredDouble = nil
        restoredWord = nil
        firstRetypedKey = nil
        overtypeNotApplied = nil
        moveNotApplied = nil
        shortcutSinceAnswer = false
        typedSinceAnswer = []
    }

    /// New activation (or another client): the client may give text again.
    public mutating func activate() {
        failedReads = 0
        lastEventTime = nil
        produced = nil
        restoredDouble = nil
        restoredWord = nil
        firstRetypedKey = nil
        caretBeforeLastDeletion = nil
        overtypeNotApplied = nil
        moveNotApplied = nil
        shortcutSinceAnswer = false
        typedSinceAnswer = []
        answersStillWhileWaiting = false
        field = FieldReplacement()
        probedEarly = false
    }
}
