import LynkKeyShared
import SwiftUI

/// "Typing" (mockup "SettingsTyping"), with the system shortcut that switches input
/// sources (D2).
struct TypingSettingsView: View {
    @Environment(SettingsModel.self) private var model
    var shortcut: InputSourceShortcut.Reading = {
        #if DEBUG
            if let reading = DebugCapture.shortcutArgument { return reading }
        #endif
        return InputSourceShortcut.read()
    }()

    var body: some View {
        @Bindable var model = model
        SettingsPage {
            Section {
                TypingPreviewCard(settings: model.settings)
            }

            Section {
                LabeledContent("Typing method") {
                    HStack(alignment: .top, spacing: 6) {
                        ForEach(LynkKeySettings.TypingMethod.allCases, id: \.self) { method in
                            PictureChoice(
                                value: method, selection: $model.settings.typingMethod,
                                title: Text(verbatim: method.title)
                            ) { MethodPicture(method: method) }
                        }
                    }
                }
                .layoutProbe("segmented")
                LabeledContent("Tone mark placement") {
                    HStack(alignment: .top, spacing: 6) {
                        ForEach(LynkKeySettings.TonePlacement.allCases, id: \.self) { placement in
                            PictureChoice(
                                value: placement, selection: $model.settings.tonePlacement,
                                title: Text(verbatim: placement.title)
                            ) {
                                Text(verbatim: placement == .modern ? "hoà" : "hòa")
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(.primary)
                            }
                        }
                    }
                }
                Toggle(isOn: $model.settings.freeMarking) {
                    Text("Free mark placement")
                    Text("Type mark keys anywhere after the vowel")
                }
            }

            Section(header: Text("Switch Vietnamese ↔ English")) {
                LabeledContent {
                    HStack(spacing: 8) {
                        ShortcutValue(reading: shortcut)
                        Button("Change…") { SystemSettings.openKeyboard() }
                            .layoutProbe("button")
                            .accessibilityHint(
                                Text("Open \(SystemUINames.system().systemSettings)"))
                    }
                } label: {
                    Text("Input source shortcut")
                    Text(
                        "Uses the macOS shortcut; change it in \(SystemUINames.system().keyboardPath)"
                    )
                }
            }
        }
    }
}

/// What the chosen method types: the keys above, the letter below.
private struct MethodPicture: View {
    let method: LynkKeySettings.TypingMethod

    var body: some View {
        let example = SettingsSamples.picture(method)
        VStack(spacing: 1) {
            Text(verbatim: example.keys.map(String.init).joined(separator: " "))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)
            Text(verbatim: example.result)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.primary)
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

/// The card that opens the page: a sentence as the engine writes it with the current settings,
/// above the keys typed.
struct TypingPreviewCard: View {
    let settings: LynkKeySettings

    var body: some View {
        let example = SettingsSamples.preview(settings)
        VStack(spacing: 10) {
            Text(verbatim: example.result)
                .font(.system(size: 24, weight: .semibold))
                .contentTransition(.opacity)
            Text(verbatim: example.keys)
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .animation(.easeOut(duration: 0.2), value: settings)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(example.keys) becomes \(example.result)"))
        .layoutProbe("firstRow")
    }
}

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
