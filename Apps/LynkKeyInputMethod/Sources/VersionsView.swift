import LynkKeyShared
import SwiftUI

/// Better ways to say the message being written (D48). The one Tab takes is lit, the first at the
/// start; ↑ and ↓ light another, and a click takes any of them.
struct VersionsView: View {
    enum Act {
        case choose(String)
        /// Nothing more for this message.
        case skip
        /// Nothing more in any chat.
        case turnOff
    }

    let versions: [String]
    var chosen = 0
    let act: (Act) -> Void

    static let margin: CGFloat = 20
    private static let corner: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HintTitle("Lynk polishes:")
                .padding(.horizontal, 18)
                .padding(.top, 11)
            VStack(alignment: .leading, spacing: 3) {
                ForEach(versions, id: \.self) { version in
                    if version != versions.first {
                        Rectangle().fill(PanelInk.line).frame(height: 1).padding(.horizontal, 11)
                    }
                    row(version)
                }
            }
            .padding(7)
            Rectangle().fill(PanelInk.line).frame(height: 1)
            HStack(spacing: 0) {
                quiet(.skip) {
                    KeyHint("Esc")
                    Text("Skip")
                }
                if versions.count > 1 {
                    HStack(spacing: 6) {
                        KeyHint("↑↓")
                        Text("Choose")
                    }
                    .typeface(size: 11.5)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                }
                Spacer()
                quiet(.turnOff) {
                    Image(systemName: "bell.slash").font(.system(size: 10, weight: .medium))
                    Text("Turn Off")
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
        }
        .foregroundStyle(PanelInk.text)
        .frame(width: 360)
        .panelBackground(RoundedRectangle(cornerRadius: Self.corner, style: .continuous))
        // Room for the shadow.
        .padding(Self.margin)
        .environment(\.controlActiveState, .key)
    }

    private func row(_ version: String) -> some View {
        let isChosen = version == versions[chosen]
        return Button {
            act(.choose(version))
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(verbatim: ChatTokens.shown(version))
                    .typeface(size: 13.5, weight: isChosen ? .medium : .regular)
                    .lineSpacing(2)
                    .lineLimit(4)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isChosen { KeyHint("Tab") }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
        }
        .buttonStyle(LitButtonStyle(corner: Self.corner - 7))
        .background(
            .tint.opacity(isChosen ? 0.2 : 0),
            in: RoundedRectangle(cornerRadius: Self.corner - 7, style: .continuous))
    }

    /// What is wanted less often than the versions, and looks it.
    private func quiet(_ what: Act, @ViewBuilder label: () -> some View) -> some View {
        let label = label()
        return Button {
            act(what)
        } label: {
            HStack(spacing: 6) { label }
                .typeface(size: 11.5)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .frame(height: 24)
        }
        .buttonStyle(LitButtonStyle(corner: 7))
    }
}

/// The name of a key, drawn as one.
private struct KeyHint: View {
    let name: String
    init(_ name: String) { self.name = name }

    var body: some View {
        Text(verbatim: name)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5)
            .frame(height: 16)
            .background(
                .primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

/// Under the icon in the menu bar, once the user has turned the suggestions off: this is the place
/// to turn them on again.
struct ChatsAreOffView: View {
    /// The icon is in the menu bar; else the system's menu stands there.
    let hasIcon: Bool
    let turnOn: () -> Void

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: "bell.slash.fill")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 32, height: 32)
                .background(.primary.opacity(0.09), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("Chat suggestions are off").typeface(size: 13, weight: .semibold)
                Text(hasIcon ? "Click this icon to turn them on." : "Turn them on in Lynk Key.")
                    .typeface(size: 11.5)
                    .foregroundStyle(.secondary)
            }
            .fixedSize()
            Button(action: turnOn) {
                Text("Turn On").typeface(size: 12, weight: .medium)
                    .padding(.horizontal, 11)
                    .frame(height: 26)
            }
            .buttonStyle(LitButtonStyle(corner: 13, resting: 0.1))
        }
        .foregroundStyle(PanelInk.text)
        .padding(.leading, 13)
        .padding(.trailing, 14)
        .padding(.vertical, 12)
    }
}

/// Asked once in each chat app, before anything there is read by itself (D48).
struct ChatQuestionView: View {
    let app: String
    let service: String
    let answer: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .top, spacing: 6) {
                    LynkMark()
                    Text("Suggest better ways to say it in \(app)?")
                        .typeface(size: 13, weight: .semibold)
                }
                Text("When you pause, your message and the chat above go to \(service).")
                    .typeface(size: 12)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Spacer()
                button("No", isMain: false)
                button("Turn On", isMain: true)
            }
        }
        .foregroundStyle(PanelInk.text)
        .padding(14)
        .frame(width: 320)
        .panelBackground(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(VersionsView.margin)
        .environment(\.controlActiveState, .key)
    }

    private func button(_ title: LocalizedStringKey, isMain: Bool) -> some View {
        Button {
            answer(isMain)
        } label: {
            Text(title).typeface(size: 12, weight: .medium).padding(.horizontal, 12)
                .frame(height: 24)
        }
        .buttonStyle(LitButtonStyle(corner: 12, resting: isMain ? 0.16 : 0.07))
    }
}
