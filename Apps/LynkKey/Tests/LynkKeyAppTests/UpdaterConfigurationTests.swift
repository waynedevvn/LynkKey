import Foundation
import LynkKeyShared
import Testing

@testable import LynkKey

// The strings the views show come from the test runner's `Bundle.main`, so the tests see the English keys.

@Suite("Updater choice (D7)")
struct UpdaterConfigurationTests {
    @Test("an updater only with both SUFeedURL (https) and SUPublicEDKey")
    func choice() {
        let feed = "https://waynedevvn.github.io/LynkKey/appcast.xml"
        #expect(
            UpdaterConfiguration.isConfigured(info: ["SUFeedURL": feed, "SUPublicEDKey": "abc="]))
        // The development build: neither key (the "Sparkle keys" phase deletes them).
        #expect(!UpdaterConfiguration.isConfigured(info: ["SUEnableAutomaticChecks": true]))
        #expect(!UpdaterConfiguration.isConfigured(info: nil))
        #expect(!UpdaterConfiguration.isConfigured(info: ["SUFeedURL": feed]))
        #expect(!UpdaterConfiguration.isConfigured(info: ["SUPublicEDKey": "abc="]))
        #expect(
            !UpdaterConfiguration.isConfigured(info: ["SUFeedURL": feed, "SUPublicEDKey": " "]))
        #expect(
            !UpdaterConfiguration.isConfigured(info: ["SUFeedURL": "", "SUPublicEDKey": "abc="]))
        #expect(
            !UpdaterConfiguration.isConfigured(info: [
                "SUFeedURL": "$(LYNKKEY_SPARKLE_FEED_URL)", "SUPublicEDKey": "abc=",
            ]))
        #expect(
            !UpdaterConfiguration.isConfigured(info: [
                "SUFeedURL": "http://waynedevvn.github.io/LynkKey/appcast.xml",
                "SUPublicEDKey": "abc=",
            ]))
        #expect(
            !UpdaterConfiguration.isConfigured(info: ["SUFeedURL": 1, "SUPublicEDKey": "abc="]))
    }

    @Test("the test runner, like a development build, has no updater and no update search words")
    func thisBuild() {
        #expect(!UpdaterConfiguration.isConfiguredForThisApp)
        let words = SettingsSection.updates.keywordResources.map(\.key)
        #expect(!words.contains("Check for Updates…"))
        #expect(words.contains("Report a Problem…"))
    }
}
