import LynkKeyShared
import SwiftUI

/// Other ways to say the message being written (D48); Tab takes the first, a click any of them.
struct VersionsView: View {
    let versions: [String]
    let choose: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(versions, id: \.self) { version in
                Button {
                    choose(version)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(verbatim: version)
                            .font(.system(size: 13))
                            .lineLimit(4)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "arrow.right.to.line")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .opacity(version == versions.first ? 1 : 0)
                            .accessibilityLabel(Text(verbatim: "Tab"))
                            .accessibilityHidden(version != versions.first)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .contentShape(Rectangle())
                }
                .buttonStyle(LitButtonStyle(corner: 8))
            }
        }
        .foregroundStyle(PanelInk.text)
        .padding(6)
        .frame(width: 340)
        .panelBackground(RoundedRectangle(cornerRadius: 14, style: .continuous))
        // Room for the shadow.
        .padding(Self.margin)
        .environment(\.controlActiveState, .key)
    }

    static let margin: CGFloat = 16
}

/// Asked once in each chat app, before anything there is read by itself (D48).
struct ChatQuestionView: View {
    let app: String
    let service: String
    let answer: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Suggest better ways to say it in \(app)?")
                    .font(.system(size: 13, weight: .semibold))
                Text("When you pause, your message and the chat above go to \(service).")
                    .font(.system(size: 12))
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
            Text(title).font(.system(size: 12, weight: .medium)).padding(.horizontal, 12)
                .frame(height: 24)
        }
        .buttonStyle(LitButtonStyle(corner: 12, resting: isMain ? 0.16 : 0.07))
    }
}
