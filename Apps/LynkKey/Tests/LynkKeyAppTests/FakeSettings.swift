import Foundation
import Testing

@testable import LynkKey

@MainActor
final class FakeSettings: SystemSettingsControl {
    var running = false
    /// Quits when asked (false: stays, as with an unsaved-changes sheet).
    var honoursTerminate = true
    var removedFiles = 2
    var log: [String] = []
    /// Shared with the fake sources to record the order of every call.
    var order: Order?

    var isRunning: Bool { running }
    func terminate() {
        log.append("terminate")
        order?.log.append("terminate")
        if honoursTerminate { running = false }
    }
    func clearKeyboardCache() -> (removed: Int, failed: Int) {
        log.append("clearCache")
        order?.log.append("clearCache")
        return (removedFiles, 0)
    }
}
