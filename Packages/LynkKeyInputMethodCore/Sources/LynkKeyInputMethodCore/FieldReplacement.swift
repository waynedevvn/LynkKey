import Foundation

/// How a field applies `insertText(_:replacementRange:)`, learnt from one extra
/// `selectedRange` right after a replacement, at most `probeLimit` times per activation (N3).
///
/// A field that selects the range and types the new text later, as JetBrains Runtime does,
/// runs a Return or Tab sent on with the replacement on the selection and drops the new text,
/// so there they do not restore (D4); hence `InPlaceComposer.probeFieldEarly`.
struct FieldReplacement {
    enum Classification: String {
        /// Still probing.
        case unclassified = "-"
        /// The answer after a replacement is the replaced range, selected.
        case selectsThenTypes = "sel"
        /// The answer after a replacement is the caret after the new text.
        case appliesAtOnce = "once"
        /// Probes ran out without telling.
        case unknown = "unk"
    }

    /// What one probe showed.
    enum Evidence: String {
        case selectionHeld = "S"
        case applied = "A"
        case other = "O"
    }

    /// Probes per activation at most.
    static let probeLimit = 3

    private(set) var classification = Classification.unclassified
    private var probes = 0

    var isProbing: Bool { classification == .unclassified }

    /// Classifies from the answer to `selectedRange` right after `text` replaced `range`.
    /// `answerBefore`: the key's own answer before the replacement. A selected range that was
    /// already the answer before shows nothing about this replacement: an app answering from
    /// a cache while still applying an earlier replacement of the same range (D11 "Vùng thay
    /// còn chọn").
    mutating func note(
        answer: NSRange, answerBefore: NSRange?, replaced range: NSRange,
        insertedLength: Int
    ) -> Evidence {
        probes += 1
        let evidence: Evidence
        if range.length > 0, answer == range, answer != answerBefore {
            evidence = .selectionHeld
        } else if answer
            == NSRange(location: range.location.addingSaturated(insertedLength), length: 0)
        {
            evidence = .applied
        } else {
            evidence = .other
        }
        switch evidence {
        case .selectionHeld: classification = .selectsThenTypes
        case .applied: classification = .appliesAtOnce
        case .other: if probes >= Self.probeLimit { classification = .unknown }
        }
        return evidence
    }
}
