import AppKit
import LynkKeyShared
import SwiftUI

// Pieces shared by the Settings pages, the add-rule sheet and the onboarding window. The
// custom pieces are mockup content with no system equivalent (D9); `SettingsCard`,
// `SettingsColors` and `settingsButton` serve the onboarding window only.

/// Page and card backgrounds of the onboarding window: system colors swapped by appearance
/// so the card is lighter than the page in both (D9), as in the mockup.
enum SettingsColors {
    static let page = Color(
        nsColor: NSColor(name: "LynkKeySettingsPage") { appearance in
            appearance.isDark ? .controlBackgroundColor : .underPageBackgroundColor
        })

    static let card = Color(
        nsColor: NSColor(name: "LynkKeySettingsCard") { appearance in
            appearance.isDark ? .underPageBackgroundColor : .controlBackgroundColor
        })

    static let separator = Color(nsColor: .separatorColor)
}

extension NSAppearance {
    var isDark: Bool { bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }
}

/// A Settings page: a grouped `Form` with System Settings' metrics (D9), after the banners.
/// `search` is the Apps page's toolbar search field.
struct SettingsPage<Content: View>: View {
    var search: Binding<String>?
    var searchPrompt: Text?
    @ViewBuilder var content: Content

    init(
        search: Binding<String>? = nil, searchPrompt: Text? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.search = search
        self.searchPrompt = searchPrompt
        self.content = content()
    }

    var body: some View {
        Form {
            TamperedBanner()
            NotEnabledBanner()
            content
        }
        .formStyle(.grouped)
        .modifier(HardTopScrollEdge())
        .modifier(PageSearch(text: search, prompt: searchPrompt))
    }
}

/// The system's hard scroll-edge effect under the toolbar on macOS 26+, so content scrolled
/// under it never shows through the title (docs/internal/UIChecks.md item 9).
struct HardTopScrollEdge: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.scrollEdgeEffectStyle(.hard, for: .top)
        } else {
            content
        }
    }
}

/// The page's toolbar search field at the trailing side, as the "SettingsApps" artboard has it.
private struct PageSearch: ViewModifier {
    let text: Binding<String>?
    let prompt: Text?

    func body(content: Content) -> some View {
        if let text {
            if #available(macOS 26, *) {
                content
                    // Pushes the search field to the trailing edge.
                    .toolbar { ToolbarSpacer(.flexible) }
                    .searchable(text: text, placement: .toolbar, prompt: prompt)
            } else {
                content.searchable(text: text, placement: .toolbar, prompt: prompt)
            }
        } else if #available(macOS 26, *) {
            // Keeps the toolbar's height on a page with no item of its own (D9): without an
            // item SwiftUI drops the toolbar and no API keeps an empty one
            // (docs/internal/research/SwiftUIWindowAPI.md, "Chiều cao thanh công cụ").
            content.toolbar { ToolbarSpacer(.flexible) }
        } else {
            content
        }
    }
}

/// Secondary text in a Form row or section header, as System Settings' subtitle.
struct Subtitle: View {
    let text: Text
    init(_ text: Text) { self.text = text }

    var body: some View {
        text
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A section header with a description under the title, above the card, as System
/// Settings does (Notifications pane).
struct SectionHeader: View {
    let title: Text
    let description: Text

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            title
            Subtitle(description)
                .fontWeight(.regular)
        }
    }
}

/// A rounded card holding rows (onboarding).
struct SettingsCard<Content: View>: View {
    var padding: CGFloat = 0
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SettingsColors.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(SettingsColors.separator, lineWidth: 1)
        }
    }
}

/// 12 pt secondary text.
struct Hint: View {
    let text: Text
    init(_ text: Text) { self.text = text }

    var body: some View {
        text
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    /// Onboarding buttons as in the mockup.
    func settingsButton() -> some View {
        self.controlSize(.large).buttonBorderShape(.capsule)
    }

}

/// Capsule label: configuration chips, "Suggested", example keys. A label, not a control.
/// On a selected row (`backgroundProminence` increased) it turns white on a translucent white
/// capsule, as the "SettingsAppsSelected" artboard draws it.
struct Chip: View {
    @Environment(\.backgroundProminence) private var prominence
    let text: Text
    var height: CGFloat = 22
    var fontSize: CGFloat = 12
    var monospaced = false
    /// Emphasized: the result of an example.
    var emphasized = false

    init(
        _ text: Text, height: CGFloat = 22, fontSize: CGFloat = 12,
        monospaced: Bool = false, emphasized: Bool = false
    ) {
        self.text = text
        self.height = height
        self.fontSize = fontSize
        self.monospaced = monospaced
        self.emphasized = emphasized
    }

    var body: some View {
        text
            .font(
                .system(
                    size: fontSize, weight: emphasized ? .semibold : .regular,
                    design: monospaced ? .monospaced : .default)
            )
            .foregroundStyle(foreground)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 9)
            .frame(height: height)
            .background(background, in: Capsule())
    }

    private var onSelection: Bool { prominence == .increased }

    private var foreground: AnyShapeStyle {
        if onSelection { return AnyShapeStyle(Color(nsColor: .alternateSelectedControlTextColor)) }
        return emphasized ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary)
    }

    private var background: AnyShapeStyle {
        onSelection ? AnyShapeStyle(Color.white.opacity(0.22)) : AnyShapeStyle(.fill.tertiary)
    }
}

/// "New" badge: accent fill with the system's text-on-accent color.
struct NewBadge: View {
    var body: some View {
        Text("New")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color(nsColor: .alternateSelectedControlTextColor))
            .padding(.horizontal, 7)
            .padding(.vertical, 1)
            .background(Color.accentColor, in: Capsule())
    }
}

/// "keys › result" as two chips from the engine (`TypingExample`); VoiceOver reads
/// "%@ becomes %@".
struct ExampleChips: View {
    let example: TypingExample

    var body: some View {
        HStack(spacing: 6) {
            Chip(Text(verbatim: keysText), monospaced: true)
            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
            Chip(Text(verbatim: example.result), emphasized: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(keysText) becomes \(example.result)"))
    }

    private var keysText: String {
        example.displayed.isEmpty ? example.keys : "\(example.displayed) + \(example.keys)"
    }
}

/// Lays chips out left to right and wraps to the next line when the row is full.
struct WrappingHStack: Layout {
    var spacing: CGFloat = 14
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        var maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                y += lineHeight + lineSpacing
                x = 0
                lineHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: proposal.width ?? maxX, height: y + lineHeight)
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += lineHeight + lineSpacing
                x = bounds.minX
                lineHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

/// The "Lynk Key isn’t turned on in your input sources" banner, first on every page while Lynk Key is
/// not enabled, in the states of `InputMethodActions.banner` (docs/internal/UI.md, "Cửa sổ
/// Cài đặt › Banner").
struct NotEnabledBanner: View {
    @Environment(InputSourceStatus.self) private var status
    @Environment(\.inputMethodActions) private var actions
    @Environment(\.openWindow) private var openWindow
    /// Inside the Settings window, where `openWindow` does not reach (`SettingsEnvironment`).
    @Environment(\.settingsOpenWindow) private var settingsOpenWindow

    var body: some View {
        let ui = SystemUINames.system()
        let state = actions?.banner ?? .idle
        switch state {
        case .enabled:
            noticeBanner(
                probe: "banner.enabled", leading: tile(.green, symbol: "checkmark"),
                title: Text("Lynk Key Is On"), hint: enabledHint
            ) {
                Button("Hide") { actions?.dismissBanner() }
            }
        case .working:
            noticeBanner(
                probe: "banner.working",
                leading: ProgressView().controlSize(.small).frame(width: 28, height: 28)
                    .accessibilityHidden(true),
                title: Text("Waiting for you to click \(ui.allow)"),
                hint: Text(
                    "The dialog is in the \(ui.systemSettings) window. Click \(ui.allow) to turn on Lynk Key."
                )
            ) {
                Button("Try Again") { enable() }
            }
            .accessibilityAddTraits(.updatesFrequently)
        case .notEnabled, .failed:
            noticeBanner(
                probe: "banner.notEnabled",
                leading: tile(.orange, symbol: "exclamationmark.triangle.fill"),
                title: Text("Couldn’t Turn On Lynk Key"),
                hint: Text(
                    "Click Try Again, then \(ui.allow), or add it yourself: \(ui.inputSourcesPath) › \(ui.edit) › + › \(ui.vietnamese) › Lynk Key."
                )
            ) {
                Button("Try Again") { enable() }
            }
            .onChange(of: status.isEnabled) { _, isEnabled in
                actions?.inputSourcesChanged(isEnabled: isEnabled)
            }
        case .idle:
            if status.isEnabled == false {
                noticeBanner(
                    probe: "banner.idle",
                    leading: tile(.orange, symbol: "exclamationmark.triangle.fill"),
                    title: Text("Lynk Key isn’t turned on in your input sources"),
                    hint: Text("You can still change settings, but you can’t type Vietnamese yet.")
                ) {
                    Button("Turn On Again") { enable() }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    /// The real shortcut (N5); without a readable one, only the first half.
    private var enabledHint: Text {
        guard let actions else { return Text("Choose Lynk Key from the Input menu.") }
        switch (actions.shortcut.shortcut, actions.englishLayout) {
        case (let shortcut?, let layout?):
            return Text(
                "Choose Lynk Key from the Input menu, or press \(shortcut.inlineText) to switch between Lynk Key and “\(layout)”."
            )
        case (let shortcut?, nil):
            return Text(
                "Choose Lynk Key from the Input menu, or press \(shortcut.inlineText) to switch between Lynk Key and an English keyboard."
            )
        default:
            return Text("Choose Lynk Key from the Input menu.")
        }
    }

    private func tile(_ tint: Color, symbol: String) -> some View {
        // As large as the app icons in Form rows.
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(tint, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .accessibilityHidden(true)
    }

    private func enable() {
        guard let actions else {
            // Previews and tests: no installer, only guide (N4).
            SystemSettings.openKeyboard()
            return
        }
        Task {
            if await actions.enableFromBanner() {
                (settingsOpenWindow ?? openWindow)(id: OnboardingScene.id)
            }
        }
    }
}

/// "Lynk Key’s input method on this Mac has been changed" (mockup "SettingsTampered"): the
/// installed input method is not genuine (`InputMethodInstaller.installedIsGenuine`).
struct TamperedBanner: View {
    @Environment(\.inputMethodActions) private var actions

    var body: some View {
        if let actions, actions.installedTampered {
            noticeBanner(
                leading: Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(
                        Color.red, in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                    )
                    .accessibilityHidden(true),
                title: Text("Lynk Key’s input method on this Mac has been changed"),
                hint: actions.reinstall == .failed
                    ? Text(
                        "Couldn’t reinstall. Uninstall Lynk Key, then install it again from a fresh download."
                    )
                    : Text(
                        "The input method was replaced or modified after it was installed. Reinstall to type with Lynk Key’s own copy."
                    )
            ) {
                Button("Reinstall") { Task { await actions.reinstallInputMethod() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(actions.reinstall == .working)
            }
        }
    }
}

/// A notice as the first section of the page's Form, on the Form's card like System
/// Settings' own notices; the tile carries the color, since a grouped Form draws no
/// `listRowBackground` (macOS 27.2).
@MainActor @ViewBuilder
private func noticeBanner<Leading: View, Buttons: View>(
    probe: String = "banner", leading: Leading, title: Text, hint: Text,
    @ViewBuilder buttons: () -> Buttons
) -> some View {
    Section {
        HStack(alignment: .center, spacing: 10) {
            leading
            VStack(alignment: .leading, spacing: 2) {
                title
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                Subtitle(hint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            buttons()
        }
        .accessibilityElement(children: .contain)
        .layoutProbe(probe)
    }
}

/// Version string for display ("1.0.0"), or nil when the bundle has none: never "?".
enum AppVersion {
    static var marketing: String? {
        guard
            let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
                as? String,
            !v.isEmpty, !v.contains("$(")
        else { return nil }
        return v
    }

    /// The git commit of this build (scripts/build/stamp-build-commit.sh), ending in "+" with
    /// uncommitted changes; nil when the build had no git.
    static let commit: String? = stampedCommit(at: Bundle.main.bundleURL)

    nonisolated static func stampedCommit(at url: URL) -> String? {
        let file = url.appendingPathComponent("Contents/Resources/BuildCommit.txt")
        guard let c = try? String(contentsOf: file, encoding: .utf8),
            !c.isEmpty, c.count <= 12
        else { return nil }
        return c
    }

    /// The installed input method's build for the development build's header card (artboard
    /// SettingsAboutDev): `buildInfo`, else its version, else "–"; nil when none is installed.
    /// It can differ from the app's own line.
    nonisolated static func installedInputMethodBuild(at url: URL) -> String? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return buildInfo(
            commit: stampedCommit(at: url), debug: CodeSignature.hasGetTaskAllow(url) == true)
            ?? InputMethodBundleFiles.info(at: url)?.shortVersion ?? "–"
    }

    /// The parentheses after a development build's version (D25): the commit, then "Debug"
    /// on a Debug build; nil when there is neither.
    nonisolated static func buildInfo(commit: String?, debug: Bool) -> String? {
        let parts = [commit, debug ? "Debug" : nil].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    static let isDebug: Bool = {
        #if DEBUG
            return true
        #else
            return false
        #endif
    }()

    /// Every build but the official one (D7, D25); only the CI release sets LYNKKEY_OFFICIAL.
    static let isDevelopmentBuild: Bool = {
        #if LYNKKEY_OFFICIAL
            return false
        #else
            return true
        #endif
    }()

    /// The build number (`CFBundleVersion`), which Sparkle compares (D7).
    static var buildNumber: String? {
        guard let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
            !v.isEmpty, !v.contains("$(")
        else { return nil }
        return v
    }

    /// The version line of the header card and the sidebar (D25): "Lynk Key 1.3.0 (6520)" on the
    /// official build, "Lynk Key 1.0.0 (a1b2c3d, Debug)" on a development one.
    static var nameAndVersion: String {
        #if DEBUG
            // `--capture-updates` only.
            if let sample = DebugCapture.releaseVersionSample { return sample }
        #endif
        return nameAndVersion(
            marketing: marketing, build: buildNumber, commit: commit, debug: isDebug,
            official: !isDevelopmentBuild)
    }

    /// `nameAndVersion`'s parentheses alone, for the About panel.
    static var buildInParentheses: String? {
        buildInParentheses(
            build: buildNumber, commit: commit, debug: isDebug, official: !isDevelopmentBuild)
    }

    /// The version in the prefilled problem report (D8, D25): the official build adds the
    /// commit, "Lynk Key 1.3.0 (6520, a1b2c3d)", which its build number does not tell.
    static var reportVersion: String {
        reportVersion(
            marketing: marketing, build: buildNumber, commit: commit, debug: isDebug,
            official: !isDevelopmentBuild)
    }

    nonisolated static func nameAndVersion(
        marketing: String?, build: String?, commit: String?,
        debug: Bool, official: Bool
    ) -> String {
        line(
            marketing: marketing,
            inside: buildInParentheses(
                build: build, commit: commit, debug: debug, official: official))
    }

    /// What follows the version in parentheses (D25): the build number on the official build,
    /// `buildInfo` on a development one.
    nonisolated static func buildInParentheses(
        build: String?, commit: String?, debug: Bool, official: Bool
    ) -> String? {
        official ? build : buildInfo(commit: commit, debug: debug)
    }

    nonisolated static func reportVersion(
        marketing: String?, build: String?, commit: String?,
        debug: Bool, official: Bool
    ) -> String {
        guard official else {
            return nameAndVersion(
                marketing: marketing, build: build, commit: commit, debug: debug, official: false)
        }
        let parts = [build, commit].compactMap { $0 }
        return line(
            marketing: marketing, inside: parts.isEmpty ? nil : parts.joined(separator: ", "))
    }

    private nonisolated static func line(marketing: String?, inside: String?) -> String {
        guard let marketing else { return "Lynk Key" }
        return inside.map { "Lynk Key \(marketing) (\($0))" } ?? "Lynk Key \(marketing)"
    }
}

// MARK: - Layout probe (tests only)

/// Reports a view's frame in window coordinates, and `.null` when the view disappears; set
/// only by `DebugCapture` and tests.
struct LayoutProbeKey: EnvironmentKey {
    static let defaultValue: (@MainActor @Sendable (String, CGRect) -> Void)? = nil
}

extension EnvironmentValues {
    var layoutProbe: (@MainActor @Sendable (String, CGRect) -> Void)? {
        get { self[LayoutProbeKey.self] }
        set { self[LayoutProbeKey.self] = newValue }
    }
}

/// The same view structure with or without a probe: a probe that changed it would lay the
/// captures out unlike the real window. Put probes on a row's content or a whole control,
/// never outside list-row modifiers.
struct LayoutProbeModifier: ViewModifier {
    @Environment(\.layoutProbe) private var probe
    let name: String

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) {
                $0.frame(in: .global)
            } action: { frame in
                probe?(name, frame)
            }
            // A view that is gone must not keep its last frame (check (f)).
            .onDisappear { probe?(name, .null) }
    }
}

extension View {
    func layoutProbe(_ name: String) -> some View {
        modifier(LayoutProbeModifier(name: name))
    }
}
