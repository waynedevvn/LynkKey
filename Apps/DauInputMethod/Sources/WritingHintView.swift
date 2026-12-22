import SwiftUI

/// What Dấu shows by the caret when the user pauses (D46): the number of mistakes, and the words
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
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(verbatim: "Tab")
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(RoundedRectangle(cornerRadius: 4).fill(.quaternary))
                }
                .font(.system(size: 13))
                .modifier(Chip())
            }
            if count > 0 {
                Button(action: open) {
                    HStack(spacing: 6) {
                        Circle().fill(.red).frame(width: 7, height: 7)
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
        .padding(5)
    }

    private struct Chip: ViewModifier {
        func body(content: Content) -> some View {
            content
                .padding(.horizontal, 10)
                .frame(height: 25)
                .background(Capsule().fill(Color(nsColor: .windowBackgroundColor)))
                .overlay(Capsule().strokeBorder(.separator, lineWidth: 0.5))
                .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
        }
    }
}
