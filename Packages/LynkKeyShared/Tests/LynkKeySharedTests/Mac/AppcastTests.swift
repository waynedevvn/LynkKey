import Foundation
import Testing

@testable import LynkKeyShared

@Suite("Appcast")
struct AppcastTests {
    private static func item(
        _ build: String, channel: String? = nil, system: String = "14.0", os: String? = nil
    ) -> String {
        """
        <item><title>0.1.0</title>
        \(channel.map { "<sparkle:channel>\($0)</sparkle:channel>" } ?? "")
        <sparkle:version>\(build)</sparkle:version>
        <sparkle:minimumSystemVersion>\(system)</sparkle:minimumSystemVersion>
        <description><![CDATA[<h3>Mới</h3><sparkle:version>99999</sparkle:version>]]></description>
        <enclosure url="https://example.com/a.dmg"\(os.map { " sparkle:os=\"\($0)\"" } ?? "")/>
        <sparkle:deltas><enclosure sparkle:version="88888" sparkle:os="windows"/></sparkle:deltas>
        </item>
        """
    }

    private static func appcast(_ items: String...) -> Appcast? {
        Appcast(
            Data(
                """
                <?xml version="1.0"?><rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
                <channel><title>Lynk Key</title>\(items.joined())</channel></rss>
                """.utf8))
    }

    private let system = OperatingSystemVersion(majorVersion: 15, minorVersion: 2, patchVersion: 0)

    @Test("only a newer build of the user's channel that this macOS runs")
    func newest() throws {
        let feed = try #require(
            Self.appcast(
                Self.item("200", channel: "beta"), Self.item("150"),
                Self.item("300", channel: "beta", system: "15.3"),
                Self.item("400", os: "windows"), Self.item("500", channel: "nightly")))
        #expect(feed.newest(above: 100, betas: true, system: system) == 200)
        #expect(feed.newest(above: 100, betas: false, system: system) == 150)
        #expect(feed.newest(above: 200, betas: true, system: system) == nil)
        #expect(feed.newest(above: 100, betas: true, skipped: 200, system: system) == nil)
        #expect(feed.newest(above: 100, betas: true, skipped: 150, system: system) == 200)
    }

    @Test("without a channel, betas count only while no stable release is out")
    func undecidedChannel() throws {
        let betas = try #require(Self.appcast(Self.item("200", channel: "beta")))
        #expect(betas.newest(above: 100, betas: nil, system: system) == 200)
        let both = try #require(
            Self.appcast(Self.item("200", channel: "beta"), Self.item("150")))
        #expect(both.newest(above: 100, betas: nil, system: system) == 150)
    }

    @Test("a system version of one or two parts equals its longer form")
    func systemVersions() throws {
        let feed = try #require(Self.appcast(Self.item("200", system: "15.2")))
        #expect(feed.newest(above: 100, betas: false, system: system) == 200)
    }

    @Test(
        "what is no whole appcast is refused",
        arguments: ["", "offline", "<html><body>Sign in</body></html>", "<rss><channel><item>"])
    func refused(_ text: String) {
        #expect(Appcast(Data(text.utf8)) == nil)
    }

    @Test("the feed that is published")
    func published() throws {
        let root = URL(fileURLWithPath: #filePath).pathComponents.dropLast(6)
        let file = URL(fileURLWithPath: NSString.path(withComponents: Array(root)))
            .appendingPathComponent("updates/appcast.xml")
        let feed = try #require(Appcast(Data(contentsOf: file)))
        #expect(!feed.items.isEmpty)
        #expect(feed.items.allSatisfy { !$0.minimumSystem.isEmpty })
    }
}
