import LynkKeyShared
import SwiftUI

/// The round button beside text the user has just selected (D46).
struct SelectionButtonView: View {
    let title: String
    let action: () -> Void

    static let size: CGFloat = 28
    static let margin: CGFloat = 12

    var body: some View {
        Button(action: action) {
            Image(systemName: "sparkles")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.tint)
                .frame(width: Self.size, height: Self.size)
                .glassBackground(Circle(), interactive: true)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        // Room for the shadow.
        .padding(Self.margin)
    }
}
