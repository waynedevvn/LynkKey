import Foundation
import Testing

@testable import LynkKey

// The owner copy of the installed input method (D37), on bundles made in temp folders.

private let appID = "com.waynedevvn.lynkkey"

/// A temp folder standing for /Applications and ~/Applications, with fake Lynk Key bundles whose
/// "code hashes" are a file inside them (`Contents/code`, one "<architecture>=<hash>" per line).
@MainActor
private struct Folders {
    let root: URL
    let applications: URL
    let userApplications: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(
            "lynkkey-owner-\(UUID().uuidString)")
        applications = root.appendingPathComponent("Applications")
        userApplications = root.appendingPathComponent("Users/u/Applications")
        try FileManager.default.createDirectory(at: applications, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: userApplications, withIntermediateDirectories: true)
    }

    func remove() { try? FileManager.default.removeItem(at: root) }

    static let release: CodeHashes = ["arm64": Data([1, 1]), "x86_64": Data([2, 2])]

    @discardableResult
    func makeApp(
        _ name: String = "LynkKey.app", in folder: URL, bundleID: String = appID,
        code: CodeHashes? = Folders.release
    ) throws -> URL {
        let url = folder.appendingPathComponent(name)
        let contents = url.appendingPathComponent("Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        try PropertyListSerialization.data(
            fromPropertyList: ["CFBundleIdentifier": bundleID], format: .xml, options: 0
        )
        .write(to: contents.appendingPathComponent("Info.plist"))
        if let code {
            let lines = code.sorted { $0.key < $1.key }.map {
                "\($0.key)=\($0.value.map { String($0) }.joined(separator: ","))"
            }
            try Data(lines.joined(separator: "\n").utf8).write(
                to: contents.appendingPathComponent("code"))
        }
        return url
    }

    /// Reads the fake hashes back; nil when the bundle has none (unsigned).
    static func hashes(_ url: URL) -> CodeHashes? {
        guard
            let text = try? String(
                contentsOf: url.appendingPathComponent("Contents/code"), encoding: .utf8)
        else { return nil }
        var result: CodeHashes = [:]
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "=")
            guard parts.count == 2 else { return nil }
            result[String(parts[0])] = Data(parts[1].split(separator: ",").compactMap { UInt8($0) })
        }
        return result
    }

    /// The check for a running copy with `running` as its hashes, and no path at all.
    func owner(running: CodeHashes? = Folders.release) -> ApplicationsOwnerCopy {
        ApplicationsOwnerCopy(
            bundleID: appID, directories: [applications, userApplications],
            runningHashes: { running }, hashes: Folders.hashes)
    }
}

@MainActor
@Suite("Owner copy (D37)")
struct OwnerCopyTests {
    /// File paths to compare (a listed folder's URLs carry a trailing slash).
    func paths(_ urls: [URL]) -> [String] { urls.map { $0.resolvingSymlinksInPath().path } }

    @Test("the copy in /Applications is the owner; the running copy is it when the hashes match")
    func inApplications() throws {
        let folders = try Folders()
        defer { folders.remove() }
        let app = try folders.makeApp(in: folders.applications)
        #expect(paths(folders.owner().candidates()) == paths([app]))
        #expect(folders.owner().runningCopyIsOwner)
        // Another build of Lynk Key running (a disk image, Downloads, a build folder).
        #expect(
            !folders.owner(running: ["arm64": Data([9]), "x86_64": Data([9])]).runningCopyIsOwner)
    }

    @Test("only in ~/Applications: that copy is the owner")
    func inUserApplications() throws {
        let folders = try Folders()
        defer { folders.remove() }
        let app = try folders.makeApp(in: folders.userApplications)
        #expect(paths(folders.owner().candidates()) == paths([app]))
        #expect(folders.owner().runningCopyIsOwner)
    }

    @Test("in both: /Applications decides, the copy in ~/Applications is not looked at")
    func inBoth() throws {
        let folders = try Folders()
        defer { folders.remove() }
        let other: CodeHashes = ["arm64": Data([7]), "x86_64": Data([8])]
        let system = try folders.makeApp(in: folders.applications, code: other)
        try folders.makeApp(in: folders.userApplications)
        #expect(paths(folders.owner().candidates()) == paths([system]))
        // The running copy equals the one in ~/Applications only: not the owner.
        #expect(!folders.owner().runningCopyIsOwner)
        #expect(folders.owner(running: other).runningCopyIsOwner)
    }

    @Test("in neither, or the folders do not exist: no owner copy")
    func nowhere() throws {
        let folders = try Folders()
        defer { folders.remove() }
        #expect(folders.owner().candidates().isEmpty)
        #expect(!folders.owner().runningCopyIsOwner)
        folders.remove()
        #expect(!folders.owner().runningCopyIsOwner)
    }

    @Test("every architecture must match: one that differs, one missing, one more → not the owner")
    func everyArchitecture() throws {
        let folders = try Folders()
        defer { folders.remove() }
        try folders.makeApp(in: folders.applications)
        #expect(
            !folders.owner(running: ["arm64": Data([1, 1]), "x86_64": Data([2, 3])])
                .runningCopyIsOwner)
        #expect(!folders.owner(running: ["arm64": Data([1, 1])]).runningCopyIsOwner)
        #expect(
            !folders.owner(running: [
                "arm64": Data([1, 1]), "x86_64": Data([2, 2]), "arm64e": Data([4]),
            ]).runningCopyIsOwner)
        #expect(CodeSignature.sameCode(Folders.release, Folders.release))
        // Nothing to compare proves nothing.
        #expect(!CodeSignature.sameCode([:], [:]))
    }

    @Test(
        "found by bundle ID, not by file name; only directly inside the folder; a link is not the bundle"
    )
    func byBundleID() throws {
        let folders = try Folders()
        defer { folders.remove() }
        // Another app that happens to be named like Lynk Key, a copy of Lynk Key one level down, and
        // a link to a copy elsewhere: none is the owner copy.
        try folders.makeApp("LynkKey.app", in: folders.applications, bundleID: "com.example.other")
        try folders.makeApp(in: folders.applications.appendingPathComponent("Utilities"))
        let elsewhere = try folders.makeApp(in: folders.root.appendingPathComponent("Downloads"))
        try FileManager.default.createSymbolicLink(
            at: folders.applications.appendingPathComponent("Link.app"),
            withDestinationURL: elsewhere)
        #expect(folders.owner().candidates().isEmpty)
        #expect(!folders.owner().runningCopyIsOwner)
        // Renamed by the user: still found, in ~/Applications since /Applications has none.
        let renamed = try folders.makeApp("Bộ gõ của tôi.app", in: folders.userApplications)
        #expect(paths(folders.owner().candidates()) == paths([renamed]))
        #expect(folders.owner().runningCopyIsOwner)
    }

    @Test("hashes that cannot be read (not signed) prove nothing: not the owner")
    func unreadable() throws {
        let folders = try Folders()
        defer { folders.remove() }
        try folders.makeApp(in: folders.applications)
        #expect(!folders.owner(running: nil).runningCopyIsOwner)
        let unsigned = try Folders()
        defer { unsigned.remove() }
        try unsigned.makeApp(in: unsigned.applications, code: nil)
        #expect(!unsigned.owner().runningCopyIsOwner)
        // No bundle ID to look for (the running copy has none): no owner copy.
        let noID = ApplicationsOwnerCopy(
            bundleID: "", directories: [folders.applications],
            runningHashes: { Folders.release }, hashes: Folders.hashes)
        #expect(!noID.runningCopyIsOwner)
    }

    @Test("the standard folders are /Applications, then Applications in the home folder")
    func standardFolders() {
        let paths = ApplicationsOwnerCopy.standardDirectories.map(\.path)
        #expect(
            paths == [
                "/Applications",
                FileManager.default.homeDirectoryForCurrentUser.path + "/Applications",
            ])
    }
}
