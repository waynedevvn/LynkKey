import Foundation
import Testing

@testable import LynkKeyShared

@Suite("CompatibilityList")
struct CompatibilityListTests {
    /// The copy shipped in the host app.
    static let shippedURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("Apps/LynkKey/Resources/CompatibilityList.json")

    static func list(_ json: String) -> CompatibilityList {
        CompatibilityList.decode(Data(json.utf8))
    }

    @Test("decodes entries and keeps list order")
    func decodes() {
        let list = Self.list(
            """
            {"version": 3, "apps": [
              {"name": "A", "bundleIDs": ["a.one", "a.two"], "suggestUnderline": true, "note": "n"},
              {"bundleIDs": ["b"], "suggestUnderline": false},
              {"bundleIDs": ["c"], "suggestUnderline": true}
            ]}
            """)
        #expect(list.version == 3)
        #expect(list.apps.count == 3)
        #expect(
            list.apps[0]
                == .init(
                    bundleIDs: ["a.one", "a.two"], name: "A", suggestUnderline: true, note: "n"))
        #expect(list.suggestedBundleIDs == ["a.one", "a.two", "c"])
        #expect(list.suggestion(for: "a.two")?.name == "A")
        #expect(list.suggestion(for: "b") == nil)
    }

    @Test("malformed entries are dropped, unknown keys ignored (D18)")
    func lenient() {
        let list = Self.list(
            """
            {"version": "x", "future": {"k": 1}, "apps": [
              {"bundleIDs": []},
              {"name": "no ids", "suggestUnderline": true},
              {"bundleIDs": "not an array"},
              42,
              {"bundleIDs": ["", "  ", 7, "ok", "ok"], "suggestUnderline": "yes", "extra": true},
              {"bundleIDs": ["good"], "suggestUnderline": true}
            ]}
            """)
        #expect(list.version == 0)
        #expect(list.apps.map(\.bundleIDs) == [["ok"], ["good"]])
        // A flag of the wrong type falls back to "no suggestion".
        #expect(list.suggestedBundleIDs == ["good"])
    }

    @Test("an unreadable or missing file gives the empty list (D18)")
    func unreadable() {
        #expect(Self.list("not json") == .empty)
        #expect(Self.list("[]") == .empty)
        #expect(Self.list("{}") == .empty)
        #expect(CompatibilityList.load(from: nil) == .empty)
        #expect(
            CompatibilityList.load(from: URL(fileURLWithPath: "/nonexistent/list.json")) == .empty)
    }

    @Test("round-trips through JSON")
    func roundTrip() throws {
        let list = CompatibilityList(
            version: 2, apps: [.init(bundleIDs: ["x"], name: "X", note: "n")])
        let data = try JSONEncoder().encode(list)
        #expect(CompatibilityList.decode(data) == list)
    }

    @Test("shipped list suggests only Ghostty, Warp and Terminal (D13, D43)")
    func shippedList() throws {
        let data = try Data(contentsOf: Self.shippedURL)
        // Strict decode too, so a typo cannot silently drop an entry.
        let raw = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let rawApps = try #require(raw["apps"] as? [[String: Any]])
        let list = CompatibilityList.decode(data)
        #expect(list.version >= 1)
        #expect(list.apps.count == rawApps.count)
        let ids = list.suggestedBundleIDs
        #expect(ids == ["com.mitchellh.ghostty", "dev.warp.Warp-Stable", "com.apple.Terminal"])
        #expect(list.suggestion(for: "com.mitchellh.ghostty")?.name == "Ghostty")
        #expect(list.suggestion(for: "dev.warp.Warp-Stable")?.name == "Warp")
        #expect(list.suggestion(for: "com.apple.Terminal")?.name == "Terminal")
        for id in [
            "com.brave.Browser", "company.thebrowser.Browser", "com.vng.zalo",
            "com.hnc.Discord", "com.tinyspeck.slackmacgap", "notion.id", "md.obsidian",
            "com.figma.Desktop", "com.google.Chrome", "com.microsoft.edgemac",
            "org.mozilla.firefox", "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92",
        ] {
            #expect(list.suggestion(for: id) == nil, "\(id)")
            #expect(
                list.apps.contains { $0.bundleIDs.contains(id) && !$0.suggestUnderline }, "\(id)")
        }
        #expect(Set(ids).count == ids.count)
        #expect(list.apps.allSatisfy { $0.name?.isEmpty == false })
    }
}
