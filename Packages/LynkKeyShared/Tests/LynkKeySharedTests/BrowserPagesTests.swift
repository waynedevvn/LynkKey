import Testing

@testable import LynkKeyShared

@Suite("Pages of a browser that keep their text from input methods (D13)")
struct BrowserPagesTests {
    @Test(
        "Google's canvas editors and no other page",
        arguments: [
            ("https://docs.google.com/document/d/abc/edit", true),
            ("https://docs.google.com/document/u/0/d/abc/edit?tab=t.0", true),
            ("https://docs.google.com/a/example.com/document/d/abc/edit", true),
            ("https://docs.google.com/presentation/d/abc/edit#slide=id.p", true),
            ("https://docs.google.com/spreadsheets/d/abc/edit", false),
            ("https://docs.google.com/forms/d/abc/edit", false),
            ("https://example.com/document/1", false),
            ("chrome://newtab/", false), ("", false),
        ])
    func pages(address: String, hides: Bool) {
        #expect(BrowserPages.hidesText(at: address) == hides)
    }
}
