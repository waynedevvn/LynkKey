import Foundation
import LynkKeyShared

/// What the refine helper last told of the page in front in each browser. It tells again while the
/// browser is in use, so what it told long ago, or before it ended, counts no more.
@MainActor
enum FrontPage {
    private static var told: [String: (hidesText: Bool, at: TimeInterval)] = [:]

    /// - Returns: nil when it is not known.
    static func hidesText(in app: String) -> Bool? {
        guard let page = told[app],
            ProcessInfo.processInfo.systemUptime - page.at < BrowserPages.toldLife
        else { return nil }
        return page.hidesText
    }

    static func note(_ hidesText: Bool, in app: String) {
        guard BrowserPages.isBrowser(app) else { return }
        told[app] = (hidesText, ProcessInfo.processInfo.systemUptime)
    }
}
