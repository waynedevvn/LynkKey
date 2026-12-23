import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

@Suite("ClientActivation (activation work on the first key when IMK sends no activateServer)")
struct ClientActivationTests {
    /// Records each `bundleIdentifier()` call and answers at once.
    private final class FakeClient {
        let bundleID: String?
        private(set) var bundleIdentifierCalls = 0

        init(bundleID: String?) { self.bundleID = bundleID }

        func bundleIdentifier() -> String? {
            bundleIdentifierCalls += 1
            return bundleID
        }
    }

    /// Records each frontmost-app lookup and answers at once.
    private final class FakeFrontmost {
        let bundleID: String?
        private(set) var calls = 0

        init(bundleID: String?) { self.bundleID = bundleID }

        func lookup() -> String? {
            calls += 1
            return bundleID
        }
    }

    private static let underlinedApp = "com.example.underlined"

    private static let settings = LynkKeySettings(appRules: [
        AppRule(bundleID: underlinedApp, underline: true)
    ])

    private func activate(
        _ activation: inout ClientActivation, client: FakeClient, frontmost: FakeFrontmost
    ) {
        activation.activate(clientBundleID: client.bundleIdentifier, frontmost: frontmost.lookup)
    }

    @Test func aNewControllerNeedsActivationOnItsFirstKey() {
        let activation = ClientActivation()
        #expect(activation.keyNeedsActivation)
        #expect(activation.app == "?")
    }

    @Test func firstKeyActivationAppliesTheAppRuleFromThatKey() {
        var activation = ClientActivation()
        let client = FakeClient(bundleID: Self.underlinedApp)
        let frontmost = FakeFrontmost(bundleID: "com.example.other")
        #expect(
            !UnderlineMode.isOn(settings: Self.settings, bundleID: activation.app, debugForced: []))

        activate(&activation, client: client, frontmost: frontmost)

        #expect(activation.app == Self.underlinedApp)
        #expect(activation.appSource == .client)
        #expect(
            UnderlineMode.isOn(settings: Self.settings, bundleID: activation.app, debugForced: []))
        #expect(client.bundleIdentifierCalls == 1)
        #expect(frontmost.calls == 0)
    }

    @Test func keysAfterAnActivationNeedNoActivation() {
        var activation = ClientActivation()
        activate(
            &activation, client: FakeClient(bundleID: Self.underlinedApp),
            frontmost: FakeFrontmost(bundleID: nil))
        #expect(!activation.keyNeedsActivation)
    }

    @Test func activateServerAfterFirstKeyActivationReadsTheAppOnceMore() {
        var activation = ClientActivation()
        let client = FakeClient(bundleID: Self.underlinedApp)
        let frontmost = FakeFrontmost(bundleID: nil)
        activate(&activation, client: client, frontmost: frontmost)  // first key

        activate(&activation, client: client, frontmost: frontmost)  // late activateServer

        #expect(client.bundleIdentifierCalls == 2)
        #expect(activation.app == Self.underlinedApp)
        #expect(!activation.keyNeedsActivation)
    }

    @Test func activateServerBeforeAnyKeyLeavesNothingForTheFirstKey() {
        var activation = ClientActivation()
        activate(
            &activation, client: FakeClient(bundleID: "com.example.app"),
            frontmost: FakeFrontmost(bundleID: nil))
        #expect(!activation.keyNeedsActivation)
    }

    @Test func eachActivateServerReadsTheClientOfThatActivation() {
        var activation = ClientActivation()
        let first = FakeClient(bundleID: "com.example.first")
        let second = FakeClient(bundleID: Self.underlinedApp)
        let frontmost = FakeFrontmost(bundleID: nil)
        activate(&activation, client: first, frontmost: frontmost)

        activate(&activation, client: second, frontmost: frontmost)

        #expect(activation.app == Self.underlinedApp)
        #expect(first.bundleIdentifierCalls == 1)
        #expect(second.bundleIdentifierCalls == 1)
    }

    @Test(arguments: [nil, ""])
    func clientWithoutBundleIDFallsBackToTheFrontmostApp(clientID: String?) {
        var activation = ClientActivation()
        let frontmost = FakeFrontmost(bundleID: Self.underlinedApp)
        activate(&activation, client: FakeClient(bundleID: clientID), frontmost: frontmost)
        #expect(activation.app == Self.underlinedApp)
        #expect(activation.appSource == .frontmost)
        #expect(frontmost.calls == 1)
    }

    @Test func noBundleIDAnywhereLeavesTheAppUnknownAndUnderlineOff() {
        var activation = ClientActivation()
        activate(
            &activation, client: FakeClient(bundleID: nil), frontmost: FakeFrontmost(bundleID: ""))
        #expect(activation.app == "?")
        #expect(activation.appSource == .unknown)
        #expect(!activation.keyNeedsActivation)
        #expect(
            !UnderlineMode.isOn(settings: Self.settings, bundleID: activation.app, debugForced: []))
    }

    @Test func anActivationWithoutBundleIDDropsThePreviousApp() {
        var activation = ClientActivation()
        activate(
            &activation, client: FakeClient(bundleID: Self.underlinedApp),
            frontmost: FakeFrontmost(bundleID: nil))
        activate(
            &activation, client: FakeClient(bundleID: nil), frontmost: FakeFrontmost(bundleID: nil))
        #expect(activation.app == "?")
    }
}
