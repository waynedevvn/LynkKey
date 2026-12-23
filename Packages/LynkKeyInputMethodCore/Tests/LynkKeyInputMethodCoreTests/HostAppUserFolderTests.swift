import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("Host app in ~/Applications (D37: the host when /Applications has none)")
struct HostAppUserFolderTests {
    let system = URL(fileURLWithPath: "/Applications/LynkKey.app")
    let user = URL(fileURLWithPath: "/Users/someone/Applications/LynkKey.app")
    let nested = URL(fileURLWithPath: "/Users/someone/Applications/Old/LynkKey.app")
    let build = URL(fileURLWithPath: "/Users/someone/build/LynkKey.app")

    func candidates(known: [URL]) -> HostApp.Candidates {
        HostApp.Candidates(
            running: [], enclosing: nil, sameVersion: [], scanned: { _ in nil }, known: known,
            systemFolder: URL(fileURLWithPath: "/Applications"),
            userFolder: URL(fileURLWithPath: "/Users/someone/Applications"))
    }

    /// The sandbox reads /Applications, not the home folder.
    func sandboxed(systemTrust: HostApp.Trust) -> (URL) -> HostApp.Trust {
        { $0.path.hasPrefix("/Applications/") ? systemTrust : .unknown }
    }

    @Test("unreadable copy directly in ~/Applications opens when /Applications has none")
    func opens() {
        let chosen = HostApp.choose(
            candidates(known: [build, user]), verify: sandboxed(systemTrust: .trusted))
        #expect(chosen?.url == user && chosen?.reason == .userApplications)
    }

    @Test("not when /Applications has a copy that passes (of any version)")
    func systemWins() {
        // The /Applications copy is of another version (`sameVersion` and `scanned` skip
        // it): it is still the host, so the ~/Applications copy is not.
        #expect(
            HostApp.choose(
                candidates(known: [system, user]), verify: sandboxed(systemTrust: .trusted)) == nil)
    }

    @Test(
        "a failing /Applications copy does not block it; a failing ~/Applications copy never opens")
    func failing() {
        let chosen = HostApp.choose(
            candidates(known: [system, user]), verify: sandboxed(systemTrust: .untrusted))
        #expect(chosen?.url == user)
        let readFailed: (URL) -> HostApp.Trust = { _ in .untrusted }
        #expect(HostApp.choose(candidates(known: [user]), verify: readFailed) == nil)
    }

    @Test("only directly inside ~/Applications, not deeper or elsewhere in the home folder")
    func directly() {
        #expect(
            HostApp.choose(
                candidates(known: [nested, build]), verify: sandboxed(systemTrust: .trusted)) == nil
        )
        #expect(HostApp.isDirectly(user, in: URL(fileURLWithPath: "/Users/someone/Applications")))
        #expect(
            !HostApp.isDirectly(nested, in: URL(fileURLWithPath: "/Users/someone/Applications")))
    }

    @Test("the user folder is in the real home folder, not a sandbox container")
    func realHome() throws {
        let folder = try #require(HostApp.userApplicationsFolder())
        #expect(folder.lastPathComponent == "Applications")
        #expect(!folder.path.contains("/Library/Containers/"))
        #expect(folder.deletingLastPathComponent().path == NSHomeDirectoryForUser(NSUserName()))
    }
}
