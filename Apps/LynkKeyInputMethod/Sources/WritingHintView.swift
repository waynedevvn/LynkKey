import LynkKeyShared
import SwiftUI

/// What Lynk Key shows by the caret when the user pauses (D46): the number of mistakes, and the words
/// that may come next.
struct WritingHintView: View {
    var count = 0
    var suggestion: String?
    let open: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            if let suggestion {
                HStack(spacing: 7) {
                    Text(verbatim: suggestion)
                        .lineLimit(1)
                    Image(systemName: "arrow.right.to.line")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text(verbatim: "Tab"))
                }
                .font(.system(size: 13))
                .modifier(Chip())
            }
            if count > 0 {
                Button(action: open) {
                    HStack(spacing: 6) {
                        Image(systemName: "text.magnifyingglass").foregroundStyle(.red)
                        Text(
                            "\(count) mistakes",
                            comment: "By the caret while writing: how many mistakes were found.")
                    }
                    .font(.system(size: 12, weight: .medium))
                    .modifier(Chip())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .fixedSize()
        // Room for the shadow.
        .padding(7)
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
