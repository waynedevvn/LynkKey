import AppKit
import Testing

@testable import LynkKey

@MainActor
@Suite("About panel")
struct AboutPanelTests {
    @Test("no build gives an empty version, so the panel never falls back to CFBundleVersion")
    func noBuild() {
        #expect(AboutPanel.options(build: nil)[.version] as? String == "")
        #expect(AboutPanel.options(build: "a1b2c3d")[.version] as? String == "a1b2c3d")
    }

    @Test("the credits link to the website and the repository")
    func links() {
        let credits = AboutPanel.credits()
        var urls: [URL] = []
        credits.enumerateAttribute(.link, in: NSRange(location: 0, length: credits.length)) {
            value, _, _ in
            if let url = value as? URL { urls.append(url) }
        }
        #expect(urls == [AboutPanel.websiteURL, AboutPanel.sourceURL])
    }
}
