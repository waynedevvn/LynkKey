import Foundation

@testable import LynkKeyInputMethodCore

/// A client whose `selectedRange` answers whatever the test sets; records every call.
final class OddClient: InPlaceClient {
    var selection: NSRange
    var selectedRangeCalls = 0
    var reads: [NSRange] = []
    var inserts: [(String, NSRange)] = []

    init(selection: NSRange) {
        self.selection = selection
    }

    func selectedRange() -> NSRange {
        selectedRangeCalls += 1
        return selection
    }

    func text(in range: NSRange) -> String? {
        reads.append(range)
        return "to"
    }

    func insertText(_ text: String, replacementRange: NSRange) {
        inserts.append((text, replacementRange))
    }

    /// A wait (N3 "Ngoại lệ sau ⌫ chưa áp") moves this clock; nothing really sleeps.
    private(set) var waitClock: TimeInterval = 0
    func pause(_ seconds: TimeInterval) { waitClock += seconds }

    /// Insertions with a replacement range (anything but NSNotFound).
    var rangedInserts: [NSRange] { inserts.map(\.1).filter { $0.location != NSNotFound } }
}
