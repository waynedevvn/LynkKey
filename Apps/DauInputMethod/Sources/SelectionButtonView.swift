import SwiftUI

/// The round button beside text the user has just selected (D46).
struct SelectionButtonView: View {
    let title: String
    let action: () -> Void

    static let size: CGFloat = 28

    var body: some View {
        Button(action: action) {
            Image(systemName: "sparkles")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: Self.size, height: Self.size)
                .background(Circle().fill(Color.accentColor))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        // Room for the shadow.
        .padding(4)
        .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
    }
}
