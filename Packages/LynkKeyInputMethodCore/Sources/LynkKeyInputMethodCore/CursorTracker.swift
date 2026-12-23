import Foundation

/// Where the caret is in the client's document, for in-place replacement (D11).
///
/// Inside a word it predicts the caret after each key, so a caret that moved without the
/// input method noticing (a click IMK did not report, an app edit) is caught before anything
/// is replaced. Across words it follows the caret with the edits leading to it, so an app
/// that answers from before its latest edits can be told from one whose text changed
/// (`rebuild`). Nothing here talks to the client; positions are UTF-16 offsets in the text
/// the client holds (NSRange), counted as `coordinates` says.
struct CursorTracker: Equatable {
    /// What the client's positions count from (D11 "Ô chỉ giữ từ trước con trỏ").
    enum Coordinates: Equatable {
        /// The start of the document or of the line: positions move by what is inserted
        /// and deleted.
        case document
        /// The text the client holds is only the word before the caret (`HeldText`): a
        /// position is the length of that text, worked out from the text this composer knows.
        case heldText
    }

    /// Kept across resets: it belongs to the client, which changes it only when its own
    /// mode changes (`useDocumentCoordinates`).
    private(set) var coordinates = Coordinates.document

    /// Where the caret should be after the latest key of the word being typed; nil at the
    /// start of a word. Not kept across a word boundary, where apps legitimately edit text
    /// (autocorrect, smart quotes).
    private(set) var predictedCaret: Int?
    /// The caret followed across words, and the edits that led to it.
    private(set) var followed = FollowedText()
    /// How many of the latest edits a late answer may lack.
    var lateness = LatenessBudget()
    /// The latest answer proved late in document coordinates, with the text read before it
    /// (`noteLateProof`), until an answer on time, an anchor or a forgotten caret.
    private(set) var provedLateAnswer: LateAnswer?
    /// The followed caret was anchored at an answer right after a shortcut, and no text read
    /// since has shown where it is (D11 "Sau phím tắt"; `resolveAfterShortcut`).
    private(set) var anchoredAfterShortcut = false

    enum Plan: Equatable {
        /// Replace this range (deleteCount UTF-16 units before the cursor).
        case replace(NSRange)
        /// No document access: `replacementRange` would be ignored.
        case unsupported
        /// The caret is not where this word left it, or there is not enough text before it.
        case mismatch
    }

    /// The replacement range for `deleteCount` UTF-16 units before the caret, given the
    /// selection the client reported.
    func plan(selection reported: NSRange, deleteCount: Int) -> Plan {
        let selection = ClientRange.sanitized(reported)
        if selection.location == NSNotFound { return .unsupported }
        if deleteCount < 0 { return .mismatch }
        if let predictedCaret, predictedCaret != selection.location { return .mismatch }
        if selection.location < deleteCount { return .mismatch }
        // A selection starting at the caret inside a word is an app's inline autocomplete,
        // since every way the user selects text resets the engine first (D11).
        return .replace(
            NSRange(
                location: selection.location - deleteCount,
                length: deleteCount + selection.length))
    }

    // MARK: - Edits

    /// The input method replaced `range` with `text`. `cursor`: the caret, when the range
    /// ends before it (keys the app applies after). `atCaret`: the text was in fact inserted
    /// at the app's caret without a range. A range or cursor outside `ClientRange.limit`
    /// forgets the caret (D18).
    mutating func didReplace(
        _ range: NSRange, text: String, cursor: Int? = nil, atCaret: Bool = false
    ) {
        let end = cursor ?? range.location.addingSaturated(range.length)
        guard ClientRange.isUsable(range), ClientRange.isUsable(position: end) else {
            invalidate()
            return
        }
        record(
            cursor: end, location: range.location,
            deleted: range.length, inserted: Array(text.utf16), atCaret: atCaret)
        predictedCaret = followed.caret
    }

    /// The input method inserted `text` at the caret without asking where it is.
    mutating func didInsertAtCursor(_ text: String) {
        if coordinates == .heldText {
            let inWord = predictedCaret != nil
            if let caret = followed.caret {
                record(
                    cursor: caret, location: caret, deleted: 0, inserted: Array(text.utf16),
                    atCaret: true)
            }
            predictedCaret = inWord ? followed.caret : nil
            return
        }
        let length = text.utf16.count
        if let predicted = predictedCaret {
            let moved = predicted.addingSaturated(length)
            predictedCaret = ClientRange.isUsable(position: moved) ? moved : nil
        }
        if let caret = followed.caret {
            record(
                cursor: caret, location: caret, deleted: 0, inserted: Array(text.utf16),
                atCaret: true)
        }
    }

    /// The input method typed a character the engine left unchanged (N3).
    mutating func typedAtCaret(_ text: String) {
        didInsertAtCursor(text)
    }

    /// Delete went to the app inside a word: it removes one letter, one UTF-16 unit
    /// (Vietnamese precomposed letters are in the BMP).
    mutating func backspacePassedThrough() {
        let inWord = predictedCaret != nil
        if let predicted = predictedCaret { predictedCaret = predicted > 0 ? predicted - 1 : nil }
        if let caret = followed.caret {
            if caret > 0 {
                record(cursor: caret, location: caret - 1, deleted: 1, inserted: [])
            } else {
                forgetFollowedCaret()
            }
        }
        if coordinates == .heldText { predictedCaret = inWord ? followed.caret : nil }
    }

    /// Delete went to the app with no word: what it removes is known only if this composer
    /// typed it and it is one unit that cannot combine with what precedes it.
    mutating func backspaceOutsideWord() {
        predictedCaret = nil
        guard let caret = followed.caret, caret > 0, let last = followed.typedBeforeCaret.last,
            Self.isWholeCharacter(last)
        else {
            forgetFollowedCaret()
            return
        }
        record(cursor: caret, location: caret - 1, deleted: 1, inserted: [])
    }

    /// The word ended: the next one starts with no prediction; the followed caret stays.
    mutating func endWord() {
        predictedCaret = nil
    }

    /// The app told where the caret is (a D20 read): follow from there. A location outside
    /// `ClientRange.limit` is forgotten (D18). `afterShortcut`: the first answer after a
    /// shortcut, which may be from before the app applied it (`anchoredAfterShortcut`).
    mutating func anchor(at location: Int, afterShortcut: Bool = false) {
        provedLateAnswer = nil
        if followed.caret != location {
            forgetFollowedCaret()
            guard ClientRange.isUsable(position: location) else { return }
            followed.caret = location
            if coordinates == .heldText, location == 0 { followed.head = .lineStart }
            // An answer on time; otherwise an app late from the start of a document stays
            // capped at `LatenessBudget.humanPaceEdits` (LateAnswerFixes.md 3.3).
            lateness.startOnTime(missing: 0)
        }
        anchoredAfterShortcut = afterShortcut && coordinates == .document
    }

    /// This tracker with its positions moved by `offset` and only its last `count` edits:
    /// the edits an answer after a shortcut may lack, where the app has them
    /// (`resolveAfterShortcut`). nil when a position falls outside the client's range.
    func moved(by offset: Int, keepingLast count: Int) -> CursorTracker? {
        var copy = self
        copy.followed.edits = Array(followed.edits.suffix(count))
        guard let caret = followed.caret,
            ClientRange.isUsable(position: caret.addingSaturated(offset)),
            copy.followed.edits.allSatisfy({ $0.location.addingSaturated(offset) >= 0 })
        else { return nil }
        copy.followed.move(by: offset)
        return copy
    }

    /// The app holds less of what this composer typed than followed: follow from `location`
    /// with no edit before it (`ShortcutResolution.kept`).
    mutating func restart(at location: Int) {
        forgetFollowedCaret()
        anchor(at: location)
    }

    /// The text read showed the caret anchored after a shortcut `offset` units from where the
    /// app has it (`resolveAfterShortcut`): every position followed moves by that much.
    mutating func moveFollowed(by offset: Int) {
        anchoredAfterShortcut = false
        provedLateAnswer = nil
        guard offset != 0 else { return }
        guard let caret = followed.caret,
            ClientRange.isUsable(position: caret.addingSaturated(offset)),
            followed.edits.allSatisfy({ $0.location.addingSaturated(offset) >= 0 })
        else {
            invalidate()
            return
        }
        followed.move(by: offset)
        if let predicted = predictedCaret { predictedCaret = predicted + offset }
    }

    /// `read`, the text the client gave before `location`, right after the caret was
    /// anchored there: with `HeldText` it tells what the client holds (`HeldText.anchored`).
    mutating func learnHeldText(_ read: [UInt16], at location: Int) {
        guard coordinates == .heldText, followed.caret == location, followed.edits.isEmpty,
            followed.typedBeforeCaret.isEmpty,
            let anchored = HeldText.anchored(read: read, at: location)
        else { return }
        followed.typedBeforeCaret = anchored.known
        followed.head = anchored.head
    }

    /// The app answered at the followed caret: it has every edit except those such an
    /// answer cannot show (`FollowedText.editsAnAnswerAtCaretMayLack`). Held text is
    /// rewritten at every word, so no such count applies there.
    mutating func answeredOnTime() {
        provedLateAnswer = nil
        lateness.startOnTime(
            missing: coordinates == .heldText ? 0 : followed.editsAnAnswerAtCaretMayLack)
    }

    /// `read`, the text before `answer`, was checked by `prove`: remembered when it proved
    /// the app late in document coordinates, forgotten otherwise.
    mutating func noteLateProof(of answer: NSRange, read: [UInt16], proved: Bool) {
        provedLateAnswer =
            proved && coordinates == .document ? LateAnswer(selection: answer, read: read) : nil
        if proved { anchoredAfterShortcut = false }
    }

    /// In a burst, `answer` and `read`, the text before it, are those last proved late, so
    /// the app is late without a new proof (D11 "App trả lời chậm"). Document coordinates
    /// only: in held text the same length comes back with each word of that length.
    func isStillProvedLate(_ answer: NSRange, read: [UInt16]) -> Bool {
        lateness.keyInBurst && coordinates == .document && followed.caret != nil
            && provedLateAnswer == LateAnswer(selection: answer, read: read)
    }

    /// The client holds only the word before the caret (`InPlaceComposer`, from its
    /// answers): positions are the length of that text from now on. The edits recorded
    /// keep the held text after each, which is all `heldTextMatch` compares.
    mutating func useHeldText() {
        coordinates = .heldText
        provedLateAnswer = nil
        anchoredAfterShortcut = false
        guard let held = followed.held else {
            invalidate()
            return
        }
        followed.caret = held.length
        if predictedCaret != nil { predictedCaret = held.length }
    }

    /// The client's answers show text past the word before the caret: positions count from
    /// the start of the document again, from the next answer.
    mutating func useDocumentCoordinates() {
        coordinates = .document
        invalidate()
    }

    /// Forget every position: engine reset, focus or client changed. `coordinates` stays.
    mutating func invalidate() {
        predictedCaret = nil
        forgetFollowedCaret()
    }

    /// Where the caret was before the latest edit, when that edit deleted text this
    /// composer knows and nothing after it: the answer of an app that has not applied a
    /// ⌫ yet (N3 "Ngoại lệ sau ⌫ chưa áp"). In either coordinates.
    var caretBeforeDeletion: Int? {
        guard let caret = followed.caret, let last = followed.edits.last, last.inserted.isEmpty,
            last.deleted > 0,
            last.deletedText?.count == last.deleted
        else { return nil }
        switch coordinates {
        case .document:
            guard last.location == caret, last.cursor == caret.addingSaturated(last.deleted) else {
                return nil
            }
        case .heldText:
            guard last.heldAfter?.length == caret else { return nil }
        }
        return last.cursor
    }

    /// The caret before the replacement whose range `answer` is, still selected; nil when
    /// `answer` is no such range.
    ///
    /// Blink applies a replacement by selecting its range, inserting, then restoring the
    /// caret, and reports the selection after each step
    /// (`InputMethodController::ReplaceTextAndKeepSelection`). An answer between the first two
    /// is that range over the text from before the edit: the app has not applied that edit
    /// and those after it (D11 "App trả lời chậm").
    func caretBeforeReplacing(_ answer: NSRange) -> Int? {
        guard answer.length > 0, answer.location != NSNotFound, followed.caret != nil else {
            return nil
        }
        let scanned = min(lateness.replayLimit(inWord: true), followed.edits.count)
        return followed.edits.suffix(scanned).last {
            !$0.atCaret && $0.location == answer.location && $0.deleted == answer.length
        }?.cursor
    }

    private mutating func forgetFollowedCaret() {
        provedLateAnswer = nil
        anchoredAfterShortcut = false
        followed.forget()
        lateness.forget()
    }

    private mutating func record(
        cursor: Int, location: Int, deleted: Int, inserted: [UInt16],
        atCaret: Bool = false
    ) {
        // Not where this composer thought: follow from the app's answer.
        if followed.caret != cursor { forgetFollowedCaret() }
        lateness.countEdit()
        // Following from a held-text answer: what the range starts after is that many
        // units of the word (the range replaces letters of it).
        let head: HeldText.Head =
            coordinates == .heldText && cursor - location == deleted
            ? .wordUnits(location) : .unknown
        followed.append(
            cursor: cursor, location: location, deleted: deleted, inserted: inserted,
            atCaret: atCaret,
            headIfRestarted: head)
        let next: Int?
        switch coordinates {
        case .document: next = cursor.addingSaturated(inserted.count).subtractingSaturated(deleted)
        case .heldText: next = followed.edits.last?.heldAfter?.length
        }
        if let next, ClientRange.isUsable(position: next) {
            followed.caret = next
        } else {
            forgetFollowedCaret()
        }
    }

    /// One UTF-16 unit that the app's Delete removes alone: not half of a surrogate pair,
    /// not a combining mark or joiner.
    static func isWholeCharacter(_ unit: UInt16) -> Bool {
        guard let scalar = Unicode.Scalar(unit) else { return false }
        switch scalar.properties.generalCategory {
        case .nonspacingMark, .spacingMark, .enclosingMark, .format, .control, .surrogate:
            return false
        default: return true
        }
    }
}

// MARK: - State

extension CursorTracker {
    /// An answer of the app and the text read before it.
    struct LateAnswer: Equatable {
        var selection: NSRange
        var read: [UInt16]
    }

    /// One edit of the document made by this composer or by a key it let through (⌫).
    struct Edit: Equatable {
        /// The caret before the edit.
        var cursor: Int
        /// Start of the range replaced; the range ends at or before `cursor`.
        var location: Int
        var deleted: Int
        /// The units removed, when this composer typed them (`FollowedText.typedBeforeCaret`).
        var deletedText: [UInt16]?
        var inserted: [UInt16]
        /// Inserted at the app's caret without a range (`insertText` with NSNotFound).
        /// Chromium writes such text into the cache it answers from at once (`rebuild`).
        var atCaret = false
        /// The text a client holding only the word before the caret holds after this edit
        /// (`HeldText`); nil when it depends on text this composer does not know.
        var heldAfter: HeldText?

        var caretAfter: Int {
            cursor.addingSaturated(inserted.count).subtractingSaturated(deleted)
        }
    }

    /// The caret followed across words, with the edits and the text that led to it.
    struct FollowedText: Equatable {
        /// Where the caret is once the app has applied every edit; nil when unknown (after a
        /// reset, Return, arrows, a click). Unlike `predictedCaret`, a different answer is
        /// not a mismatch by itself: the app may have edited the text at a word boundary.
        fileprivate(set) var caret: Int?
        /// The text right before `caret` that this composer typed or inserted, oldest first;
        /// may be shorter than the text there.
        fileprivate(set) var typedBeforeCaret: [UInt16] = []
        /// What precedes `typedBeforeCaret`, as far as a client that holds only the word
        /// before the caret is concerned (`HeldText`).
        fileprivate(set) var head = HeldText.Head.unknown
        /// The latest edits, oldest first.
        fileprivate(set) var edits: [Edit] = []
        /// Edits recorded so far, wrapping: tells the caller whether a key recorded one.
        /// Forgetting the caret keeps it counting.
        fileprivate(set) var editsRecorded = 0
        /// Edits past `editLimit` were dropped since the caret was followed.
        fileprivate(set) var droppedEdits = false

        /// A bound on memory, not on how late an app may be (`isBeforeHistory`).
        static let editLimit = 256
        /// Long enough to compare, past `editLimit` units of edits, the app's text before
        /// them (`rebuild`).
        static let typedLimit = 512

        /// The text a client holding only the word before the caret holds now; nil when it
        /// depends on text this composer does not know.
        var held: HeldText? { HeldText.held(after: typedBeforeCaret, head: head) }

        /// How many of the latest edits an answer at `caret` cannot show were applied: those
        /// that left the caret where it was (a mark on a letter), and before them at most one
        /// text inserted at the caret, which Chromium's cache counts at once
        /// (`docs/internal/research/LateAnswerFixes.md` 3.3).
        var editsAnAnswerAtCaretMayLack: Int {
            guard var answer = caret else { return 0 }
            var missing = 0
            var sawCacheInsertion = false
            for edit in edits.reversed() {
                guard edit.caretAfter == answer else { break }
                if edit.cursor == answer {
                    missing += 1
                } else if !sawCacheInsertion, edit.atCaret, !edit.inserted.isEmpty,
                    edit.deleted == 0
                {
                    sawCacheInsertion = true
                    answer = edit.cursor
                    missing += 1
                } else {
                    break
                }
            }
            return missing
        }

        /// How many of the latest edits replaced text before `caret` with as many units ("ư"
        /// → "w", a mark on a letter): an answer at `caret` that lacks them shows their
        /// position, only its text tells.
        var editsKeepingCaret: Int {
            guard let caret else { return 0 }
            return edits.reversed().prefix {
                $0.cursor == caret && $0.caretAfter == caret && $0.deleted > 0
            }.count
        }

        /// An answer at `position` is before every place the edits kept touched, and older
        /// edits were dropped: no edit kept can show what the app holds there, so a failed
        /// proof is no evidence against an app late by more than `editLimit` edits.
        func isBeforeHistory(_ position: Int) -> Bool {
            guard droppedEdits, let lowest = edits.lazy.map(\.location).min() else { return false }
            return position < lowest
        }

        fileprivate mutating func move(by offset: Int) {
            caret = caret.map { $0 + offset }
            for i in edits.indices {
                edits[i].cursor += offset
                edits[i].location += offset
            }
        }

        fileprivate mutating func forget() {
            caret = nil
            typedBeforeCaret = []
            head = .unknown
            edits = []
            droppedEdits = false
        }

        fileprivate mutating func append(
            cursor: Int, location: Int, deleted: Int, inserted: [UInt16],
            atCaret: Bool, headIfRestarted: HeldText.Head
        ) {
            let back = cursor - location  // units from the start of the range to the cursor
            var deletedText: [UInt16]?
            if back >= 0, deleted >= 0, deleted <= back, back <= typedBeforeCaret.count {
                let start = typedBeforeCaret.count - back
                deletedText = Array(typedBeforeCaret[start..<(start + deleted)])
                typedBeforeCaret.replaceSubrange(start..<(start + deleted), with: inserted)
            } else {
                typedBeforeCaret = back == deleted ? inserted : []
                head = back == deleted ? headIfRestarted : .unknown
            }
            if typedBeforeCaret.count > Self.typedLimit {
                typedBeforeCaret.removeFirst(typedBeforeCaret.count - Self.typedLimit)
                head = .unknown
            }
            editsRecorded &+= 1
            edits.append(
                Edit(
                    cursor: cursor, location: location, deleted: deleted,
                    deletedText: deletedText, inserted: inserted, atCaret: atCaret, heldAfter: held)
            )
            if edits.count > Self.editLimit {
                edits.removeFirst(edits.count - Self.editLimit)
                droppedEdits = true
            }
        }
    }

    /// How many of the latest edits an app may lack from an answer `rebuild` still takes
    /// as late.
    struct LatenessBudget: Equatable {
        /// At a human pace a busy page answered at most one key behind (LateAnswerFixes.md, section 4). More would
        /// also take for late a text replaced by the same letters at the same place (⌘A the
        /// input method never sees, then the word typed again), which D11 must re-read.
        static let humanPaceEdits = 2

        /// The key being handled came less than `InPlaceComposer.settleInterval` after the
        /// previous one.
        var keyInBurst = false
        /// How many of the latest edits came from keys in a burst. No person can click or
        /// press ⌘A between them, so a late answer may lack all of them (D11 "App trả lời chậm").
        fileprivate(set) var editsInBurst = 0
        /// Edits since the app last answered on time or the caret was anchored at its answer,
        /// which a late answer lacks at most; nil when neither happened since the caret was
        /// last followed.
        fileprivate(set) var editsSinceOnTimeAnswer: Int?

        /// How many edits `rebuild` may replay. Back to the last answer on time only inside a
        /// word: after a word end, text that looks late may be text the app changed into one
        /// this composer had before ("car" autocorrected to "cả", then ⌫ r).
        func replayLimit(inWord: Bool) -> Int {
            let paced = Self.humanPaceEdits + editsInBurst
            return inWord ? max(paced, editsSinceOnTimeAnswer ?? 0) : paced
        }

        /// How many edits a D20 read in Chromium's cache form may replay: back to the last
        /// answer on time, across word ends too. Autocorrect cannot leave the cache form, which
        /// ends with the unit inserted at the caret last over an older text (`prove`).
        var cacheReplayLimit: Int { replayLimit(inWord: true) }

        fileprivate mutating func countEdit() {
            editsInBurst = keyInBurst ? min(editsInBurst + 1, FollowedText.editLimit) : 0
            if let since = editsSinceOnTimeAnswer {
                editsSinceOnTimeAnswer = min(since + 1, FollowedText.editLimit)
            }
        }

        fileprivate mutating func startOnTime(missing: Int) {
            editsSinceOnTimeAnswer = missing
        }

        fileprivate mutating func forget() {
            editsInBurst = 0
            editsSinceOnTimeAnswer = nil
        }
    }
}
