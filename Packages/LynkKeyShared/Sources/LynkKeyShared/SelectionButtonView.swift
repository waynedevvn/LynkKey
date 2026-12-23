import SwiftUI

/// The round button beside text the user has just selected (D46).
public struct SelectionButtonView: View {
    let title: String
    let symbol: String
    let action: () -> Void

    public static let size: CGFloat = 24
    public static let margin: CGFloat = 12

    public init(title: String, symbol: String = "sparkles", action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            // Filled, as the system's main buttons are: glass is lost on a dark page.
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: Self.size, height: Self.size)
                .background(Circle().fill(.tint))
                .overlay(Circle().strokeBorder(.white.opacity(0.3), lineWidth: 0.75))
                .shadow(color: .black.opacity(0.3), radius: 3, y: 1)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        // Room for the shadow.
        .padding(Self.margin)
    }
}
