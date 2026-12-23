import AppKit
import LynkKeyShared
import SwiftUI
import Testing

@testable import LynkKey

/// Appcasts as `SUAppcast.items.map(\.channel)`.
enum Feed {
    /// Before the first stable release: betas only.
    static let betasOnly: [String?] = ["beta", "beta"]
    /// After it: the promoted last beta has lost its tag, a newer beta follows.
    static let withStable: [String?] = ["beta", nil, "beta"]
}
