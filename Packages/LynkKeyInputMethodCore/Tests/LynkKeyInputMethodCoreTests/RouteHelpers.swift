import Foundation
import Testing

@testable import LynkKeyInputMethodCore

/// `⌫` Backspace; anything else is a character.
func routes(_ keys: String) -> [KeyRoute] {
    keys.unicodeScalars.map { $0 == "⌫" ? .backspace : .character($0) }
}

/// Whether the app handles `route` itself after in-place mode handled it (`outcome`): ⌫,
/// Return, Tab, reset keys and a character over a selection (`.overtype`, N3 "Ngoại lệ gõ
/// đè vùng chọn"). Any other character is the input method's to type (N3); one left to the
/// app is recorded as an issue.
func leftToApp(
    _ route: KeyRoute, _ outcome: InPlaceComposer.Outcome,
    sourceLocation: SourceLocation = #_sourceLocation
) -> Bool {
    guard !outcome.consumed else { return false }
    if outcome.kind == .overtype { return true }
    if case .character(let c) = route {
        Issue.record(
            "N3: character \(String(Character(c)).debugDescription) left to the app in in-place mode",
            sourceLocation: sourceLocation)
        return false
    }
    return true
}
