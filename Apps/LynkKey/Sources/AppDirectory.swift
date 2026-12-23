import AppKit
import LynkKeyShared
import SwiftUI

/// An app's icon, hidden from VoiceOver since the row reads the name. Sizes as System
/// Settings' app rows, one-line and with a secondary line
/// (docs/internal/research/SystemSettingsReference.md, "Icon ứng dụng trong hàng").
struct AppIcon: View {
    static let singleLine: CGFloat = 24
    static let twoLine: CGFloat = 32

    let bundleID: String
    let size: CGFloat

    var body: some View {
        Image(nsImage: AppDirectory.icon(for: bundleID))
            .resizable()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Names and icons of installed apps, through Launch Services.
@MainActor
enum AppDirectory {
    static func url(for bundleID: String) -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
    }

    nonisolated static func name(at url: URL) -> String {
        FileManager.default.displayName(atPath: url.path)
            .replacingOccurrences(of: ".app", with: "", options: [.anchored, .backwards])
    }

    /// The installed app's name, else the rule's, else the bundle ID.
    static func name(for rule: AppRule) -> String {
        name(for: rule.bundleID, else: rule.displayName)
    }

    static func name(for bundleID: String, else name: String? = nil) -> String {
        if let url = url(for: bundleID) { return self.name(at: url) }
        return name ?? bundleID
    }

    /// The suggested bundle IDs of `list` that are installed on this Mac.
    static func installedSuggestions(in list: CompatibilityList) -> Set<String> {
        Set(list.suggestedBundleIDs.filter { url(for: $0) != nil })
    }

    static func icon(for bundleID: String) -> NSImage {
        if let url = url(for: bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSWorkspace.shared.icon(for: .application)
    }
}
