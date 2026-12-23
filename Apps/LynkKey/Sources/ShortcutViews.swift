import LynkKeyShared
import SwiftUI

/// The value of the shortcut row: the keycaps, or a word saying there is none or it could not
/// be read, never a guessed shortcut (N5; artboards SettingsTypingNoShortcut,
/// SettingsTypingShortcutUnknown).
struct ShortcutValue: View {
    let reading: InputSourceShortcut.Reading

    var body: some View {
        switch reading {
        case .shortcut(let shortcut):
            ShortcutKeycaps(shortcut: shortcut)
        case .none:
            status(Text("Not Set"))
        case .unknown:
            status(Text("Couldn’t Read"))
        }
    }

    /// System Settings' value text.
    private func status(_ text: Text) -> some View {
        text
            .foregroundStyle(.secondary)
            .accessibilityLabel(Text("Current shortcut"))
            .accessibilityValue(text)
    }
}

/// The input-source shortcut as keycaps. `inSentence` draws inside running text
/// (`ShortcutSentence`), with the sentence's style.
struct ShortcutKeycaps: View {
    let shortcut: InputSourceShortcut
    var size: Keycap.Size = .regular
    var inSentence = false

    var body: some View {
        if !shortcut.isEmpty {
            HStack(spacing: size.spacing) {
                ForEach(Array(shortcut.keys.enumerated()), id: \.offset) { _, key in
                    cap(key)
                }
                if shortcut.globeKey {
                    if !shortcut.keys.isEmpty {
                        if inSentence {
                            Text("or")
                                .padding(.horizontal, 1)
                        } else {
                            // System Settings' value text.
                            Text("or")
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 2)
                        }
                    }
                    cap("🌐")
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Current shortcut"))
            .accessibilityAddTraits(.isStaticText)
            .accessibilityValue(Text(verbatim: spokenValue(shortcut)))
        }
    }

    /// In a sentence the caps keep the primary color, even in a secondary hint.
    @ViewBuilder private func cap(_ key: String) -> some View {
        if inSentence {
            Keycap(key, size: size).foregroundStyle(.primary)
        } else {
            Keycap(key, size: size)
        }
    }

    private func spokenValue(_ shortcut: InputSourceShortcut) -> String {
        var parts = [shortcut.keys.joined(separator: " ")]
        if shortcut.globeKey { parts.append("🌐") }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// A key cap as the mockup draws it; System Settings shows shortcuts as text. `.small` sits
/// in a hint (artboard OnboardingNotSelected).
struct Keycap: View {
    enum Size {
        case regular, small

        var height: CGFloat { self == .regular ? 24 : 18 }
        var fontSize: CGFloat { self == .regular ? 12 : 11 }
        var padding: CGFloat { self == .regular ? 6 : 4 }
        var radius: CGFloat { self == .regular ? 6 : 4 }
        /// Between the caps of one shortcut.
        var spacing: CGFloat { self == .regular ? 4 : 3 }
    }

    let key: String
    var size: Size = .regular
    init(_ key: String, size: Size = .regular) {
        self.key = key
        self.size = size
    }

    var body: some View {
        Text(verbatim: key)
            .font(.system(size: size.fontSize))
            .padding(.horizontal, size.padding)
            .frame(minWidth: size.height, minHeight: size.height, maxHeight: size.height)
            .background(.fill, in: RoundedRectangle(cornerRadius: size.radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: size.radius, style: .continuous)
                    .strokeBorder(.separator, lineWidth: 1)
            }
    }
}

extension LynkKeySettings.TypingMethod {
    var title: String {
        switch self {
        case .telex: String(localized: "Telex")
        case .vni: String(localized: "VNI")
        case .simpleTelex: String(localized: "Simple Telex")
        }
    }
}

extension LynkKeySettings.TonePlacement {
    var title: String {
        switch self {
        case .modern: String(localized: "Modern")
        case .classic: String(localized: "Classic")
        }
    }
}

/// Segments of equal width across the row (macOS 26+: flexible button sizing); the
/// system's intrinsic width on macOS 14–15.
struct FlexibleSegments: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.buttonSizing(.flexible)
        } else {
            content
        }
    }
}
