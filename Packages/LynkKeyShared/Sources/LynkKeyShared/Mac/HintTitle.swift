import SwiftUI

/// Tells whose panel this is, and what Lynk does in it: it stands over another app.
public struct HintTitle: View {
    private let words: LocalizedStringKey
    public init(_ words: LocalizedStringKey) { self.words = words }

    public var body: some View {
        HStack(spacing: 5) {
            LynkMark()
            Text(words).typeface(size: 11.5).foregroundStyle(.secondary)
        }
    }
}

/// The app's icon, as small as a letter.
public struct LynkMark: View {
    /// Straight from the file: the icon service of macOS may not answer, and typing would wait.
    @MainActor private static let icon: NSImage =
        Bundle.main.url(forResource: "AppIcon", withExtension: "icns")
        .flatMap(NSImage.init(contentsOf:)) ?? NSImage()

    public init() {}

    public var body: some View {
        Image(nsImage: Self.icon)
            .resizable()
            .interpolation(.high)
            .frame(width: 15, height: 15)
            .accessibilityHidden(true)
    }
}
