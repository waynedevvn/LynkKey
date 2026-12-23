import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("HostApp scan of the Applications folder")
struct HostAppScanTests {
    /// A folder with fake app bundles: (file name, bundle ID, version, build).
    static func folder(_ apps: [(String, String, String, String)]) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(
            "HostAppScan-\(UUID().uuidString)")
        for (name, id, short, build) in apps {
            let contents = dir.appendingPathComponent(name).appendingPathComponent("Contents")
            try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
            let plist: [String: Any] = [
                "CFBundleIdentifier": id, "CFBundlePackageType": "APPL",
                "CFBundleShortVersionString": short, "CFBundleVersion": build,
            ]
            try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
                .write(to: contents.appendingPathComponent("Info.plist"))
        }
        return dir
    }

    @Test("finds the host app with the same version, not other apps or versions")
    func sameVersion() throws {
        let dir = try Self.folder([
            ("Another.app", "com.example.other", "0.1.0", "1"),
            ("LynkKey old.app", "com.example.lynkkey", "0.0.9", "1"),
            ("LynkKey.app", "com.example.lynkkey", "0.1.0", "1"),
        ])
        defer { try? FileManager.default.removeItem(at: dir) }
        let found = HostApp.scan(
            [dir], hostID: "com.example.lynkkey", version: .init(short: "0.1.0", build: "1"))
        #expect(found?.lastPathComponent == "LynkKey.app")
    }

    @Test("nothing when no copy has the same version, or the folder is missing")
    func noMatch() throws {
        let dir = try Self.folder([("LynkKey.app", "com.example.lynkkey", "0.0.9", "1")])
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(
            HostApp.scan(
                [dir], hostID: "com.example.lynkkey", version: .init(short: "0.1.0", build: "1"))
                == nil
        )
        let missing = dir.appendingPathComponent("none")
        #expect(
            HostApp.scan(
                [missing], hostID: "com.example.lynkkey", version: .init(short: "0.1.0", build: "1")
            )
                == nil)
    }
}
