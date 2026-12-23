import AppKit

/// "About Lynk Key": the system's About panel (D9) with the build D25 names, a line on what Lynk Key is
/// and its links. The copyright line is `NSHumanReadableCopyright` (InfoPlist.xcstrings).
@MainActor
enum AboutPanel {
    static let websiteURL = URL(string: "https://github.com/waynedevvn/LynkKey/releases")!
    static let sourceURL = URL(string: "https://github.com/waynedevvn/LynkKey")!

    static func show() {
        NSApp.orderFrontStandardAboutPanel(
            options: options(build: AppVersion.buildInParentheses))
    }

    /// An empty `build` leaves the parentheses out; without the key the panel would show
    /// `CFBundleVersion`, which is no commit.
    static func options(build: String?) -> [NSApplication.AboutPanelOptionKey: Any] {
        [.version: build ?? "", .credits: credits()]
    }

    /// The panel's info area: the tagline, then both links on one line.
    static func credits() -> NSAttributedString {
        let text = NSMutableAttributedString(
            string: String(localized: "Vietnamese input method for macOS") + "\n")
        text.append(link(String(localized: "Website"), to: websiteURL))
        let emSpace = "\u{2003}"
        text.append(NSAttributedString(string: emSpace))
        text.append(link(String(localized: "Source Code on GitHub"), to: sourceURL))
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.paragraphSpacing = 4
        text.addAttributes(
            [
                .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                .foregroundColor: NSColor.labelColor,
                .paragraphStyle: paragraph,
            ], range: NSRange(location: 0, length: text.length))
        return text
    }

    private static func link(_ title: String, to url: URL) -> NSAttributedString {
        NSAttributedString(string: title, attributes: [.link: url])
    }
}
