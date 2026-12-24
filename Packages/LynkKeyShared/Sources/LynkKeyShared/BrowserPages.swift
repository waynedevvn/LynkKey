#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// The web browsers, and the pages in them that keep their text from input methods.
public enum BrowserPages {
    public static func isBrowser(_ bundleID: String) -> Bool {
        browsers.contains(bundleID) || bundleID.hasPrefix("com.google.Chrome.app.")
            || bundleID.hasPrefix("com.apple.Safari.WebApp.")
    }

    /// Whether the page at `address` draws its own text: the editors of Google that draw on a canvas.
    /// Any other page that does is found out by its caret (`HiddenText` of the input method).
    public static func hidesText(at address: String) -> Bool {
        guard let url = URL(string: address), url.host() == "docs.google.com" else {
            return false
        }
        let editors: Set = ["document", "presentation", "drawings"]
        return !editors.isDisjoint(with: url.pathComponents)
    }

    /// How often the helper tells of the page in front though it is the same, and how long that
    /// counts, in seconds.
    public static let tellTime: TimeInterval = 15
    public static let toldLife: TimeInterval = 40

    private static let browsers: Set<String> = [
        "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.dev",
        "com.google.Chrome.canary", "org.chromium.Chromium", "com.apple.Safari",
        "com.apple.SafariTechnologyPreview", "com.microsoft.edgemac", "com.brave.Browser",
        "company.thebrowser.Browser", "company.thebrowser.dia", "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera", "ai.perplexity.comet", "com.openai.atlas",
    ]
}
