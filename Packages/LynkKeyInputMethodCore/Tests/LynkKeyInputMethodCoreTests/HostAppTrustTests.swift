import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("Host app candidates and their signature (HostApp.accepts, HostAppSignature)")
struct HostAppTrustTests {
    let a = URL(fileURLWithPath: "/Applications/LynkKey.app")
    let b = URL(fileURLWithPath: "/Applications/LynkKey copy.app")
    let home = URL(fileURLWithPath: "/Users/someone/build/LynkKey.app")

    @Test("unchecked copies open only when running or enclosing; untrusted never")
    func policy() {
        for reason in [
            HostApp.Reason.running, .enclosing, .sameVersion, .applicationsFolder,
            .userApplications, .onlyKnown,
        ] {
            #expect(HostApp.accepts(.trusted, reason: reason))
            #expect(!HostApp.accepts(.untrusted, reason: reason))
        }
        #expect(HostApp.accepts(.unknown, reason: .running))
        #expect(HostApp.accepts(.unknown, reason: .enclosing))
        // choose checks /Applications first
        #expect(HostApp.accepts(.unknown, reason: .userApplications))
        #expect(!HostApp.accepts(.unknown, reason: .sameVersion))
        #expect(!HostApp.accepts(.unknown, reason: .applicationsFolder))
        #expect(!HostApp.accepts(.unknown, reason: .onlyKnown))
    }

    func candidates(
        running: [URL] = [], enclosing: URL? = nil, sameVersion: [URL] = [],
        scanned: [URL] = [], known: [URL] = []
    ) -> HostApp.Candidates {
        HostApp.Candidates(
            running: running, enclosing: enclosing, sameVersion: sameVersion,
            scanned: { accept in scanned.first(where: accept) }, known: known,
            systemFolder: URL(fileURLWithPath: "/Applications"),
            userFolder: URL(fileURLWithPath: "/Users/someone/Applications"))
    }

    @Test("an untrusted running copy is skipped for the next trusted candidate")
    func skipUntrusted() {
        let verify: (URL) -> HostApp.Trust = { $0 == self.a ? .untrusted : .trusted }
        let chosen = HostApp.choose(candidates(running: [a, b]), verify: verify)
        #expect(chosen?.url == b && chosen?.reason == .running)
        let next = HostApp.choose(candidates(running: [a], sameVersion: [a, b]), verify: verify)
        #expect(next?.url == b && next?.reason == .sameVersion)
    }

    @Test("a copy that cannot be checked opens only as running or enclosing")
    func unknownCopies() {
        let verify: (URL) -> HostApp.Trust = { _ in .unknown }
        #expect(HostApp.choose(candidates(running: [home]), verify: verify)?.reason == .running)
        #expect(HostApp.choose(candidates(enclosing: home), verify: verify)?.reason == .enclosing)
        #expect(
            HostApp.choose(
                candidates(sameVersion: [a], scanned: [a], known: [home]), verify: verify) == nil)
    }

    @Test("the scan and the only known copy also need a trusted signature")
    func scanAndOnlyKnown() {
        let trusted: (URL) -> HostApp.Trust = { $0 == self.b ? .trusted : .untrusted }
        #expect(HostApp.choose(candidates(scanned: [a, b]), verify: trusted)?.url == b)
        #expect(HostApp.choose(candidates(known: [a]), verify: trusted) == nil)
        #expect(HostApp.choose(candidates(known: [b]), verify: trusted)?.reason == .onlyKnown)
    }

    @Test(
        "signature check: unreadable is unknown, an unsigned bundle is untrusted, no team is unknown"
    )
    func signature() throws {
        let missing = URL(fileURLWithPath: "/nonexistent-\(UUID().uuidString)/LynkKey.app")
        #expect(
            HostAppSignature.trust(missing, hostID: "com.example.lynkkey", teamID: "ABCDE12345")
                == .unknown)
        let dir = try HostAppScanTests.folder([("LynkKey.app", "com.example.lynkkey", "0.1.0", "1")]
        )
        defer { try? FileManager.default.removeItem(at: dir) }
        let fake = dir.appendingPathComponent("LynkKey.app")
        #expect(
            HostAppSignature.trust(fake, hostID: "com.example.lynkkey", teamID: "ABCDE12345")
                == .untrusted)
        #expect(
            HostAppSignature.trust(fake, hostID: "com.example.lynkkey", teamID: nil) == .unknown)
    }

    @Test("requirement text refuses values that cannot be quoted")
    func requirementText() {
        #expect(
            HostAppSignature.requirementText(
                identifier: "com.example.lynkkey", teamID: "ABCDE12345")
                == "anchor apple generic and identifier \"com.example.lynkkey\" and certificate leaf[subject.OU] = \"ABCDE12345\""
        )
        #expect(
            HostAppSignature.requirementText(identifier: "a\" or anchor trusted", teamID: "X")
                == nil)
        #expect(
            HostAppSignature.requirementText(identifier: "com.example.lynkkey", teamID: "") == nil)
    }

    @Test("the Security check accepts a signed system app for its signer, refuses another team")
    func systemApp() throws {
        let calculator = URL(fileURLWithPath: "/System/Applications/Calculator.app")
        try #require(FileManager.default.fileExists(atPath: calculator.path))
        #expect(
            HostAppSignature.isValid(
                calculator, requirement: "anchor apple and identifier \"com.apple.calculator\""))
        #expect(
            !HostAppSignature.isValid(
                calculator,
                requirement: HostAppSignature.requirementText(
                    identifier: "com.apple.calculator", teamID: "ABCDE12345")!))
        #expect(
            HostAppSignature.trust(calculator, hostID: "com.apple.calculator", teamID: "ABCDE12345")
                == .untrusted)
    }
}
