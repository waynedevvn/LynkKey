import Foundation
import LynkKeyShared
import Testing

@testable import LynkKeyRefineApp

@Suite("The look for a new version (D7)")
final class UpdateLookTests {
    private let folder = FileManager.default.temporaryDirectory
        .appendingPathComponent("lynkkey-tests-" + UUID().uuidString)
    private let app: UserDefaults
    private let store: SettingsStore

    init() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        app = try #require(UserDefaults(suiteName: folder.appendingPathComponent("app").path))
        let group = folder.appendingPathComponent("group").path
        store = SettingsStore(
            defaults: try #require(UserDefaults(suiteName: group)), suiteName: group)
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    private func look(_ feed: String?) async throws {
        let file = folder.appendingPathComponent("appcast.xml")
        try? FileManager.default.removeItem(at: file)
        try feed?.write(to: file, atomically: true, encoding: .utf8)
        let info = ["SUFeedURL": file.absoluteString, "CFBundleVersion": "100"]
        await (try #require(UpdateLook(info: info, app: app, store: store))).run()
    }

    private let beta = """
        <rss><channel><item><sparkle:version>200</sparkle:version>
        <sparkle:channel>beta</sparkle:channel></item></channel></rss>
        """

    @Test("a build without a feed never looks")
    func noFeed() {
        #expect(UpdateLook(info: ["CFBundleVersion": "1"], app: app, store: store) == nil)
    }

    @Test("finds the version, and follows the channel and the skipped version of the app")
    func finds() async throws {
        try await look(beta)
        #expect(store.foundUpdate == 200)
        app.set("stable", forKey: UpdateFeed.channelKey)
        try await look(beta)
        #expect(store.foundUpdate == nil)
        app.set("beta", forKey: UpdateFeed.channelKey)
        app.set("200", forKey: "SUSkippedVersion")
        try await look(beta)
        #expect(store.foundUpdate == nil && !store.isTimeToLook())
    }

    @Test("without an answer the look is due again, and what was found stays")
    func offline() async throws {
        try await look(nil)
        #expect(store.isTimeToLook())
        store.noteUpdate(200, at: .now - 90_000)
        try await look("<html></html>")
        #expect(store.foundUpdate == 200 && store.isTimeToLook())
    }

    @Test("does not read the feed when the user wants no checks")
    func turnedOff() async throws {
        app.set(false, forKey: "SUEnableAutomaticChecks")
        try await look(beta)
        #expect(store.foundUpdate == nil && !store.isTimeToLook())
    }
}
