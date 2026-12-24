import Foundation
import LynkKeyShared
import os

/// Looks in the app's feed for a new version while the app is closed (D7), with what the user chose
/// in the app. Sends nothing about the user or this Mac.
struct UpdateLook {
    private let feed: URL
    private let current: Int
    /// The app's own settings, Sparkle's among them.
    private let app: UserDefaults
    private let store: SettingsStore
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LynkKeyRefine", category: "update")

    /// Nil on a build that does not update itself.
    init?() {
        // LynkKey.app/Contents/Library/Helpers/LynkKeyRefine.app
        var url = Bundle.main.bundleURL
        for _ in 0..<4 { url.deleteLastPathComponent() }
        guard let host = Bundle(url: url), let id = host.bundleIdentifier,
            let app = UserDefaults(suiteName: id), let store = SettingsStore.appGroup()
        else { return nil }
        self.init(info: host.infoDictionary ?? [:], app: app, store: store)
    }

    init?(info: [String: Any], app: UserDefaults, store: SettingsStore) {
        guard let feed = (info["SUFeedURL"] as? String).flatMap(URL.init(string:)),
            let current = (info["CFBundleVersion"] as? String).flatMap(Int.init)
        else { return nil }
        (self.feed, self.current, self.app, self.store) = (feed, current, app, store)
    }

    func run() async {
        // Unset, it is what the app's Info.plist says: on.
        guard app.object(forKey: "SUEnableAutomaticChecks") as? Bool ?? true else {
            return store.noteUpdate(nil)
        }
        guard let appcast = await load() else { return }
        store.noteUpdate(
            appcast.newest(
                above: current,
                betas: app.string(forKey: UpdateFeed.channelKey).map { $0 == "beta" },
                skipped: app.string(forKey: "SUSkippedVersion").flatMap(Int.init)))
    }

    private func load() async -> Appcast? {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForResource = 60
        configuration.httpAdditionalHeaders = ["User-Agent": "LynkKey"]
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        guard let (data, response) = try? await session.data(from: feed),
            (response as? HTTPURLResponse).map({ $0.statusCode == 200 }) ?? true
        else {
            Self.logger.notice("event=update-look-offline")
            return nil
        }
        let appcast = Appcast(data)
        if appcast == nil { Self.logger.error("event=update-look-unreadable") }
        return appcast
    }
}
