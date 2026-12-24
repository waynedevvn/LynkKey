import Foundation

/// What the app and the refine helper know of the feed alike.
public enum UpdateFeed {
    /// The release channel, in the app's own defaults.
    public static let channelKey = "LynkKeyReleaseChannel"
}

/// What the refine helper, the input method and the app tell each other about a new version (D7).
extension SettingsStore {
    private static let foundKey = "UpdateFound"
    private static let lookedKey = "UpdateLookedAt"
    private static let day: TimeInterval = 86_400

    /// The build of a version newer than the one that looked; nil when there is none.
    public var foundUpdate: Int? { defaults.object(forKey: Self.foundKey) as? Int }

    /// The helper got an answer from the feed, or the app one from the user.
    public func noteUpdate(_ build: Int?, at now: Date = .now) {
        defaults.set(now, forKey: Self.lookedKey)
        guard build != foundUpdate else { return }
        defaults.set(build, forKey: Self.foundKey)
        postChange()
    }

    /// Whether a day has passed since the last answer. A clock set back does not stop the looks.
    public func isTimeToLook(at now: Date = .now) -> Bool {
        guard let last = defaults.object(forKey: Self.lookedKey) as? Date else { return true }
        return abs(now.timeIntervalSince(last)) >= Self.day
    }
}
