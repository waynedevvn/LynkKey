import LynkKeyShared
import SwiftUI

/// Tells whose panel this is, and what Lynk does in it: it comes by itself, over another app.
struct HintTitle: View {
    let words: LocalizedStringKey
    init(_ words: LocalizedStringKey) { self.words = words }

    /// For a mistake.
    init(correcting mistake: Mistake) {
        self.init(mistake.isSpelling ? "Lynk tidies spelling:" : "Lynk refines wording:")
    }

    var body: some View {
        HStack(spacing: 5) {
            LynkMark()
            Text(words).typeface(size: 11.5).foregroundStyle(.secondary)
        }
    }
}

/// The app's icon, as small as a letter.
struct LynkMark: View {
    /// Straight from the file: the icon service of macOS may not answer, and typing would wait.
    private static let icon: NSImage =
        Bundle.main.url(forResource: "AppIcon", withExtension: "icns")
        .flatMap(NSImage.init(contentsOf:)) ?? NSImage()

    var body: some View {
        Image(nsImage: Self.icon)
            .resizable()
            .interpolation(.high)
            .frame(width: 15, height: 15)
            .accessibilityHidden(true)
    }
}

/// What Lynk Key shows by the caret when the user pauses (D46): the words that may come next, and a
/// mistake it cannot underline.
struct WritingHintView: View {
    var mistake: Mistake?
    /// More mistakes than the one shown.
    var others = 0
    var suggestion: String?
    let open: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            if let suggestion {
                HStack(spacing: 7) {
                    HintTitle("Lynk suggests:")
                    Text(verbatim: suggestion)
                        .lineLimit(1)
                    Image(systemName: "arrow.right.to.line")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text(verbatim: "Tab"))
                }
                .typeface(size: 13)
                .modifier(Chip())
            }
            if let mistake {
                Button(action: open) {
                    HStack(spacing: 5) {
                        if suggestion == nil {
                            HintTitle(correcting: mistake).padding(.trailing, 2)
                        }
                        Text(verbatim: Self.short(mistake.before)).foregroundStyle(.secondary)
                            .strikethrough()
                        Image(systemName: "arrow.right").font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                        if mistake.after.allSatisfy(\.isWhitespace) {
                            Text("Remove")
                        } else {
                            Text(verbatim: Self.short(mistake.after))
                        }
                        if others > 0 {
                            Text(verbatim: "+\(others)").foregroundStyle(.secondary)
                        }
                    }
                    .typeface(size: 12, weight: .medium)
                    .modifier(Chip())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .fixedSize()
        // Room for the shadow.
        .padding(10)
    }

    private static func short(_ text: String) -> String {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.count > 28 ? text.prefix(27) + "…" : text
    }

    private struct Chip: ViewModifier {
        func body(content: Content) -> some View {
            content
                .padding(.horizontal, 11)
                .frame(height: 26)
                .glassBackground(Capsule(), interactive: true)
        }
    }
}
