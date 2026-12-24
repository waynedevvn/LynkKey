import SwiftUI

/// Lights up under the pointer. The numbers are those of the system's Writing Tools.
public struct LitButtonStyle: ButtonStyle {
    private let corner: CGFloat
    private let resting: Double
    @State private var isOver = false
    @Environment(\.colorScheme) private var scheme

    public init(corner: CGFloat, resting: Double = 0) {
        self.corner = corner
        self.resting = resting
    }

    public func makeBody(configuration: Configuration) -> some View {
        // Glass washes a tint of `.primary` out.
        let ink = scheme == .dark ? Color.white : .black
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        configuration.label
            .background(
                shape.fill(
                    ink.opacity(
                        configuration.isPressed ? resting + 0.1 : isOver ? resting + 0.05 : resting)
                )
            )
            .contentShape(shape)
            .onHover { isOver = $0 }
    }
}

/// What every app has, as an icon alone: copy, close, undo, redo, try again. All look alike and tell
/// their name under the pointer. What only Lynk Key has is written out in words instead.
public struct PanelTool: View {
    public enum Kind {
        case copy, copied, close, undo, redo, again

        var symbol: String {
            switch self {
            case .copy: "doc.on.doc"
            case .copied: "checkmark"
            case .close: "xmark"
            case .undo: "arrow.uturn.backward"
            case .redo: "arrow.uturn.forward"
            case .again: "arrow.clockwise"
            }
        }
    }

    private static let size: CGFloat = 24
    private let kind: Kind
    private let name: Text
    private let action: () -> Void

    public init(_ kind: Kind, _ name: Text, action: @escaping () -> Void) {
        self.kind = kind
        self.name = name
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: kind.symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: Self.size, height: Self.size)
        }
        .buttonStyle(LitButtonStyle(corner: Self.size / 2))
        .help(name)
        .accessibilityLabel(name)
    }
}
