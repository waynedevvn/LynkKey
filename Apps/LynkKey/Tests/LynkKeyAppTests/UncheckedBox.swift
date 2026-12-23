import AppKit
import SwiftUI

/// Hands a value to another thread in a test (the binding is read there).
final class UncheckedBox<Value>: @unchecked Sendable {
    let value: Value
    init(_ value: Value) { self.value = value }
}
