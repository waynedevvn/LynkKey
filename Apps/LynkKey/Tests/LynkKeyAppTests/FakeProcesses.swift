import Foundation
import Testing

@testable import LynkKey

@MainActor
final class FakeProcesses: InputMethodProcesses {
    var running = false
    /// The process exits when asked (an input method that listens for the request).
    var honoursQuit = true
    var log: [String] = []
    /// The process outlives `forceQuit` too.
    var survivesForceQuit = false
    var order: Order?

    func isRunning(bundleID: String) -> Bool { running }
    func requestQuit(bundleID: String) {
        log.append("requestQuit")
        order?.log.append("requestQuit")
        if honoursQuit { running = false }
    }
    func forceQuit(bundleID: String) {
        log.append("forceQuit")
        if !survivesForceQuit { running = false }
    }
    /// The bundles `launch` was asked to start, in order.
    var launched: [URL] = []
    var launchAnswer: InputMethodLaunch = .started
    func launch(bundleURL: URL, bundleID: String) async -> InputMethodLaunch {
        log.append("launch")
        order?.log.append("launch")
        launched.append(bundleURL)
        return launchAnswer
    }
}
