import Foundation
import os

@testable import LynkKeyInputMethodCore

/// A value shared between test threads.
final class Shared<Value: Sendable>: Sendable {
    private let lock: OSAllocatedUnfairLock<Value>
    init(_ value: Value) { lock = OSAllocatedUnfairLock(initialState: value) }
    var value: Value { lock.withLock { $0 } }
    func update(_ body: @Sendable (inout Value) -> Void) { lock.withLock { body(&$0) } }
}
