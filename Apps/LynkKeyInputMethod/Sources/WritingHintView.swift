import LynkKeyShared
import SwiftUI

/// Tells whose panel this is: it comes by itself, over another app.
struct SuggestionTitle: View {
    var body: some View {
        HStack(spacing: 5) {
            LynkMark()
            Text("Lynk suggests:").typeface(size: 11.5).foregroundStyle(.secondary)
        }
    }
}

/// The app's icon, as small as a letter.
struct LynkMark: View {
    var body: some View {
        Image(nsImage: NSApp.applicationIconImage)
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
                    SuggestionTitle()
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
                        if suggestion == nil { SuggestionTitle().padding(.trailing, 2) }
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
