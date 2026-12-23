import Foundation
import Testing

@testable import LynkKey

/// Whether the running copy is the owner copy (D37).
@MainActor
final class FakeOwner: OwnerCopyCheck {
    var runningCopyIsOwner = true
}
