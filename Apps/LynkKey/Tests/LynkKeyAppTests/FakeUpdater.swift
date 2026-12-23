import Foundation
import LynkKeyShared
import Testing

@testable import LynkKey

@MainActor
final class FakeUpdater: UpdaterBackend {
    var canCheckForUpdates = true
    var lastUpdateCheckDate: Date?
    var automaticallyChecksForUpdates = true
    var checks = 0
    var changed: (@MainActor @Sendable () -> Void)?

    var channelResets = 0
    func checkForUpdates() { checks += 1 }
    func allowedChannelsChanged() { channelResets += 1 }
    func observeChanges(_ changed: @escaping @MainActor @Sendable () -> Void) {
        self.changed = changed
    }
}
