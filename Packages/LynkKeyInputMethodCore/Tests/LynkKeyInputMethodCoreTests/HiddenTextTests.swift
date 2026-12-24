import Foundation
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

@Suite("Pages that keep their text from input methods (Google Docs)")
struct HiddenTextTests {
    /// In a browser, with the caret after `text`.
    private func browser(_ text: String) -> FakeSessionHost {
        let host = FakeSessionHost(text)
        host.session.apply(.defaults, underline: false, mayHideText: true)
        return host
    }

    @Test("an empty field: the first word is marked text; it is given back, so the next is not")
    func proved() {
        let host = browser("")
        host.type("guiwx")
        #expect(host.current?.marked == "gữi" && host.session.hidesText)
        host.type(" ")
        #expect(!host.session.showsText)
        host.type("thuw")
        #expect(host.session.showsText && !host.session.hidesText)
        #expect(host.current?.text == "gữi thư")
    }

    @Test("the empty address bar of the browser: no marked text")
    func addressBar() {
        let host = browser("")
        host.current!.mayBePage = false
        host.type("sao")
        #expect(host.current?.marked == "" && !host.session.hidesText)
        host.type(" theer")
        #expect(host.current?.text == "sao thể")
    }

    @Test("a page known not to hide its text: no marked text, from the first word on")
    func knownPage() {
        let host = browser("")
        host.session.pageHides = false
        host.type("thuwr")
        #expect(host.current?.marked == "" && host.current?.text == "thử")
        host.type(" gox a")
        #expect(host.current?.text == "thử gõ a" && !host.session.hidesText)
    }

    @Test("Google Docs, known by its address: marked text at once, but not in the address bar")
    func knownDocs() {
        let host = browser("x")
        host.session.pageHides = true
        host.type("hocj")
        #expect(host.current?.marked == "học")
        let bar = browser("")
        bar.session.pageHides = true
        bar.current!.mayBePage = false
        bar.type("hocj")
        #expect(bar.current?.marked == "" && bar.current?.text == "học")
    }

    @Test("from Google Docs to another tab")
    func otherTab() {
        let host = browser("x")
        host.session.pageHides = true
        host.type("hocj ")
        host.session.pageHides = false
        host.current!.document.text = ""
        host.current!.document.cursor = 0
        host.type("hocj")
        #expect(host.current?.marked == "" && host.current?.text == "học")
    }

    @Test("another page that hides its text is known by its caret after a word")
    func unknownHidden() {
        let host = browser("")
        host.session.pageHides = false
        host.type("xin ")
        host.current!.document.text = " "
        host.current!.document.cursor = 1
        host.type("hocj")
        #expect(host.current?.marked == "học")
    }

    @Test("after such a page, a click into an ordinary field")
    func fromUnknownHidden() {
        let host = browser("")
        host.session.pageHides = false
        host.type("xin ")
        host.current!.document.text = " "
        host.current!.document.cursor = 1
        host.type("hocj ")
        host.mouseDown()
        host.current!.document.text = ""
        host.current!.document.cursor = 0
        host.type("hocj")
        #expect(host.current?.marked == "" && host.current?.text == "học")
    }

    @Test("an app that answers late, still with the caret after the first letter")
    func lateCaret() {
        let host = browser("")
        host.session.pageHides = false
        host.type("ok ")
        host.current!.document.cursor = 1
        host.type("a")
        #expect(!host.session.hidesText)
    }

    @Test("Google Docs: letters typed right after a shortcut, and held until the app ran it")
    func heldInDocs() {
        let host = browser("x")
        host.session.pageHides = true
        host.key(.ignore, command: true)
        host.type("hocj")
        #expect(host.session.hidesText && host.current?.marked == "học")
    }

    @Test(
        "a caret at 1 for another reason is no such page",
        arguments: ["ab⌫⌫", "ab ⌫⌫⌫", "ok⏎", "ab.⏎"])
    func caretAtOne(keys: String) {
        let host = browser("")
        host.session.pageHides = false
        host.type(keys)
        host.current!.document.text = "\u{200B}"
        host.current!.document.cursor = 1
        host.type("hocj")
        #expect(host.current?.marked == "" && host.current?.text == "\u{200B}học")
    }

    @Test("a page that does not give it back stays with marked text")
    func hidden() {
        let host = browser("")
        host.type("guiwx ")
        // Google Docs: a caret at 1 after a text that is not what was typed.
        host.current!.document.text = "x"
        host.current!.document.cursor = 1
        host.type("thuw")
        #expect(host.session.hidesText && host.current?.marked == "thư")
    }

    @Test("a field with text is typed in place at once, and a finished word can be changed")
    func shown() {
        let host = browser("ab hocj ")
        host.type("⌫⌫z")
        #expect(!host.session.hidesText)
        let other = browser("học")
        other.type("z")
        #expect(other.current?.text == "hoc")
    }

    @Test("asked in browsers only")
    func apps() {
        #expect(HiddenText.mayBe(in: "com.google.Chrome"))
        #expect(HiddenText.mayBe(in: "com.google.Chrome.app.kjgfgldnnfoeklkmfkjfagphfepbbdan"))
        #expect(!HiddenText.mayBe(in: "com.apple.Notes"))
        let host = FakeSessionHost("x")
        host.type("guiwx")
        #expect(!host.session.underline && host.current?.text == "xgữi")
    }

    @Test(
        "a word just typed in an empty field can be changed, whatever comes between",
        arguments: [
            ("hoc ⌫s", "hóc"), ("hocj ⌫z", "hoc"), ("hocj, ⌫⌫z", "hoc"), ("chij them⌫⌫⌫⌫⌫z", "chi"),
        ])
    func finishedWord(keys: String, text: String) {
        let host = browser("")
        host.type(keys)
        #expect(host.current?.text == text)
    }

    @Test("a click after the first word: the next field is an ordinary one")
    func clickAway() {
        let host = browser("")
        host.type("xin ")
        host.mouseDown()
        host.current!.document.text = "xin hoc"
        host.current!.document.cursor = 7
        host.type("s")
        #expect(host.current?.text == "xin hóc")
    }

    @Test("a word before a comma proves the page as well")
    func comma() {
        let host = browser("")
        host.type("chaof, ")
        #expect(host.session.showsText)
    }

    @Test("another page after a shortcut the app ran by itself, or a paste into a new document")
    func otherPage() {
        let host = browser("ab ")
        host.type("chaof em ")
        #expect(host.session.showsText)
        _ = host.session.unseenShortcut(time: 100, client: host.current!)
        host.current!.document.text = "x"
        host.current!.document.cursor = 1
        host.type("hocj")
        #expect(host.current?.marked == "học")

        let new = browser("")
        new.key(.ignore, command: true)
        new.current!.document.text = "đã dán vào đây"
        new.current!.document.cursor = 14
        new.type("hocj")
        #expect(new.current?.marked == "học")
    }
}
