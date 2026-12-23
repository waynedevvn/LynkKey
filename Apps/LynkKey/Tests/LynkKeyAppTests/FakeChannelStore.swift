import AppKit
import LynkKeyShared
import SwiftUI
import Testing

@testable import LynkKey

@MainActor
final class FakeChannelStore: ReleaseChannelStore {
    var channel: ReleaseChannel?
    var stableReleaseExists: Bool?
    init(channel: ReleaseChannel? = nil, stableReleaseExists: Bool? = nil) {
        self.channel = channel
        self.stableReleaseExists = stableReleaseExists
    }
}
