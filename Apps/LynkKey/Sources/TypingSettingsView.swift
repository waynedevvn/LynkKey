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
                PreviewCard(settings: model.settings)
            }

            Section(header: Text("Typing method")) {
                // No row label: the section title names it. System Settings spans such a
                // control across the row (Sound).
                Picker("Typing method", selection: $model.settings.typingMethod) {
                    ForEach(LynkKeySettings.TypingMethod.allCases, id: \.self) { method in
                        Text(verbatim: method.title).tag(method)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .modifier(FlexibleSegments())
                .layoutProbe("segmented")
                Picker(selection: $model.settings.tonePlacement) {
                    ForEach(LynkKeySettings.TonePlacement.allCases, id: \.self) { placement in
                        Text(verbatim: placement.title).tag(placement)
                    }
                } label: {
                    Text("Tone mark placement")
                    Text("Modern: hoà, thuý · Classic: hòa, thúy")
                }
                .pickerStyle(.segmented)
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

/// The "Preview" row: chips for the configuration, then keys › result from the engine with
/// the current settings.
struct PreviewCard: View {
    let settings: LynkKeySettings

    var body: some View {
        let example = SettingsSamples.preview(settings)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("Preview")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                Chip(Text(settings.typingMethod.title))
                Chip(Text(settings.tonePlacement.title))
            }
            HStack(spacing: 10) {
                // Two equal boxes would cut the keys at the window's fixed width.
                PreviewBox(fills: false) {
                    Text(verbatim: example.keys)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
                    .accessibilityHidden(true)
                PreviewBox {
                    Text(verbatim: example.result)
                        .font(.system(size: 16, weight: .semibold))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(example.keys) becomes \(example.result)"))
        }
        .layoutProbe("firstRow")
    }
}

/// One box of the preview, on a system fill. `fills` takes the room left in the row;
/// otherwise it is as wide as its content.
struct PreviewBox<Content: View>: View {
    var fills = true
    @ViewBuilder var content: Content

    var body: some View {
        content
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, 12)
            .frame(
                maxWidth: fills ? .infinity : nil, minHeight: 40, maxHeight: 40, alignment: .leading
            )
            .fixedSize(horizontal: !fills, vertical: false)
            .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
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
