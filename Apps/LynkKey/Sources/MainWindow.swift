import AppKit
import LynkKeyShared
import SwiftUI

/// The app's one window, in four tabs: what everyone uses, the AI, the shortcuts, and what few ever
/// change.
/// Made of the system's own controls, which take on the look of the macOS they run on (D9).
struct MainWindow: View {
    enum Tab: String, CaseIterable, Identifiable {
        case home, ai, shortcuts, advanced
        var id: String { rawValue }
        var title: LocalizedStringResource {
            switch self {
            case .home: "Home"
            case .ai: "Writing with AI"
            case .shortcuts: "Shortcuts"
            case .advanced: "Advanced"
            }
        }
    }

    @State var tab: Tab = .home
    @State private var addsService = false
    @Environment(\.inputMethodActions) private var actions
    @Environment(\.updates) private var updates
    nonisolated static let width: CGFloat = 560

    var body: some View {
        Form {
            TamperedBanner()
            NotEnabledBanner()
            switch tab {
            case .home: HomeTab { tab = .ai }
            case .ai: AITab(adds: $addsService)
            case .shortcuts: ShortcutsTab()
            case .advanced: AdvancedTab()
            }
        }
        .formStyle(.grouped)
        // The window is as tall as the tab, so there is nothing to scroll.
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: Self.width)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Page", selection: $tab) {
                    ForEach(Tab.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        // Asked elsewhere, which has just opened this window or brought it forward.
        .onAppear(perform: doWhatWasAsked)
        .onReceive(
            NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
        ) { _ in doWhatWasAsked() }
    }

    private func doWhatWasAsked() {
        guard let store = SettingsStore.appGroup() else { return }
        if store.take(.addService) { (tab, addsService) = (.ai, true) }
        if store.take(.update) { updates?.checkWhenAllowed() }
    }
}

/// A white icon on a tile, as System Settings marks its rows.
struct Tile: View {
    let glyph: LynkGlyph.Name
    let color: Color

    init(_ glyph: LynkGlyph.Name, _ color: Color) {
        self.glyph = glyph
        self.color = color
    }

    var body: some View {
        LynkGlyph(glyph, size: 18, plain: true)
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(color, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

/// A title, a line below it, and a control level with the middle of both.
struct SettingRow<Trailing: View>: View {
    var tile: Tile?
    let title: Text
    var detail: Text?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 10) {
            tile
            VStack(alignment: .leading, spacing: 2) {
                title
                if let detail { Subtitle(detail) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
    }
}

/// A row with a switch.
struct SwitchRow: View {
    var tile: Tile?
    let title: Text
    var detail: Text?
    @Binding var isOn: Bool

    var body: some View {
        SettingRow(tile: tile, title: title, detail: detail) {
            Toggle(isOn: $isOn) { title }.labelsHidden()
        }
    }
}

// MARK: - Home

/// Try it here, and the three things Lynk Key helps with.
struct HomeTab: View {
    @Environment(SettingsModel.self) private var model
    @State private var text = ""
    @State private var isWorking = false
    @State private var note: LocalizedStringResource?
    let openAI: () -> Void

    var body: some View {
        @Bindable var model = model
        let settings = model.settings
        Section {
            SettingRow(title: Text("Typing method")) {
                Picker("Typing method", selection: $model.settings.typingMethod) {
                    ForEach(LynkKeySettings.TypingMethod.allCases, id: \.self) {
                        Text(verbatim: $0.title).tag($0)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            .layoutProbe("firstRow")
            HStack(spacing: 10) {
                TextField(
                    "Try typing here…", text: $text, prompt: Text("Try typing here…"),
                    axis: .vertical
                )
                .labelsHidden()
                .multilineTextAlignment(.leading)
                .lineLimit(1...4)
                if isWorking {
                    ProgressView().controlSize(.small)
                } else if let note {
                    Text(note).typeface(.callout).foregroundStyle(.secondary).lineLimit(1)
                }
                Button(text.isEmpty ? "Try an Example" : "Correct") { Task { await correct() } }
                    .disabled(isWorking)
            }
        } header: {
            VStack(spacing: 4) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 56, height: 56)
                    .accessibilityHidden(true)
                Text(verbatim: "Lynk Key").typeface(.title2, weight: .semibold)
                Subtitle(Text("Type Vietnamese and write better")).fontWeight(.regular)
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 6)
        }
        .onChange(of: text) { if !isWorking { note = nil } }

        Section {
            SwitchRow(
                tile: Tile(.mistakes, .green), title: Text("Point out my mistakes"),
                detail: Text("Underlined as you write. Click a word to correct it."),
                isOn: $model.settings.pointsOutMistakes)
            SwitchRow(
                tile: Tile(.nextWords, .blue), title: Text("Suggest the next words"),
                detail: Text("Press Tab to take them."),
                isOn: $model.settings.suggestNext)
            SwitchRow(
                tile: Tile(.rewrite, .teal), title: Text("Suggest better ways to say it in chats"),
                detail: Text("When you pause. Tab takes the first, Esc closes."),
                isOn: $model.settings.suggestVersions)
            SwitchRow(
                tile: Tile(.selection, .purple), title: Text("Help with selected text"),
                detail: Text("Click the button beside it."),
                isOn: $model.settings.aiRefine)
        } header: {
            Text("While you write").chosenTypeface(.headline)
        }

        Section {
            SwitchRow(
                tile: Tile(.translate, .orange), title: Text("Translate what I select"),
                detail: Text("Click the button beside it. In any app."),
                isOn: Binding {
                    settings.offersAnywhere
                } set: { isOn in
                    model.settings.offersAnywhere = isOn
                    if isOn { ServiceHelper.offerAnywhere(isAsked: true) }
                })
            SettingRow(
                tile: Tile(.area, .pink), title: Text("Translate a picture or part of the screen"),
                detail: Text("Also in the menu bar.")
            ) {
                Button("Choose Area…") {
                    // This window may cover what the user wants to read.
                    NSApp.hide(nil)
                    ServiceHelper.tell(.readScreen)
                }
            }
        } header: {
            Text("While you read").chosenTypeface(.headline)
        }

        Section {
            SettingRow(
                tile: settings.aiService == nil ? Tile(.thisMac, .gray) : Tile(.service, .indigo),
                title: settings.aiService.map { Text("Using \($0.name)") }
                    ?? Text("Using the AI of this Mac"),
                detail: settings.aiService == nil
                    ? Text("Free and private. Connect a service to translate and rewrite too.")
                    : Text("Corrects, rewrites, translates and writes for you.")
            ) { Button("Change…", action: openAI) }
        }
    }

    private func correct() async {
        if text.isEmpty { text = "Em đã gữi báo cáo, chị sem giúp em nhé." }
        isWorking = true
        note = nil
        let before = text
        let reply = await ServiceHelper.ask(.correct(before))
        switch reply {
        case .corrected(let after, let count):
            if text == before { text = after }
            note = count == 0 ? "No mistakes" : "\(count) fixed"
        case .failed(let problem): note = problem.words
        default: note = RefineProblem.failed.words
        }
        // After the change of `text` was seen.
        try? await Task.sleep(for: .milliseconds(50))
        isWorking = false
    }
}

extension LynkKeySettings {
    /// Spelling and grammar are one thing to the user.
    var pointsOutMistakes: Bool {
        get { checkSpelling }
        set {
            checkSpelling = newValue
            checkGrammar = newValue
        }
    }
}

extension RefineProblem {
    /// Short, beside what was tried.
    var words: LocalizedStringResource {
        switch self {
        case .wrongKey: "This key doesn’t work."
        case .noCredit: "This account is out of credit."
        case .offline: "Can’t reach the service."
        case .noService: "Turn on Apple Intelligence, or connect a service."
        case .failed: "That didn’t work."
        }
    }
}

// MARK: - Advanced

/// What most people never open: each line is right as it is.
struct AdvancedTab: View {
    @Environment(SettingsModel.self) private var model
    @Environment(\.inputMethodActions) private var actions
    @Environment(\.updates) private var updates
    @State private var isAddingRule = false

    var body: some View {
        @Bindable var model = model
        Section {
            SettingRow(title: Text("Place tone marks")) {
                Picker("Place tone marks", selection: $model.settings.tonePlacement) {
                    Text(verbatim: "hoà").tag(LynkKeySettings.TonePlacement.modern)
                    Text(verbatim: "hòa").tag(LynkKeySettings.TonePlacement.classic)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            .layoutProbe("firstRow")
            SwitchRow(
                title: Text("Mark keys anywhere in the word"),
                detail: Text(
                    "\(model.settings.typingMethod == .vni ? "tuong7" : "tuongw") gives \("tương")."
                ),
                isOn: $model.settings.freeMarking)
            SwitchRow(
                title: Text("Leave foreign words as typed"),
                detail: Text("English words keep their letters."),
                isOn: $model.settings.autoRestore)
            SwitchRow(
                title: Text("Add marks to a finished word"),
                detail: Text("Put the cursor after it and type the mark."),
                isOn: $model.settings.addMarksToTypedWords)
            Picker("Extra consonants", selection: $model.settings.advanced) {
                ForEach(LynkKeySettings.Advanced.allCases, id: \.self) { Self.name($0).tag($0) }
            }
        } header: {
            Text("Typing").chosenTypeface(.headline)
        }

        Section {
            LoginRows()
            SwitchRow(
                title: Text("One icon in the menu bar"), detail: Text("Hides the one of macOS."),
                isOn: $model.settings.ownMenuBarIcon)
            SettingRow(
                title: Text("Wrong text in an app?"),
                detail: Text("Try underlining while you type there.")
            ) { Button("Choose App…") { isAddingRule = true } }
            ForEach(model.settings.appRules) { rule in
                HStack(spacing: 10) {
                    AppIcon(bundleID: rule.bundleID, size: 24)
                    Text(verbatim: AppDirectory.name(for: rule))
                    Spacer()
                    Button("Remove") { model.settings.removeRule(for: rule.bundleID) }
                }
            }
        } header: {
            Text("On this Mac").chosenTypeface(.headline)
        }
        .sheet(isPresented: $isAddingRule) { AddAppRuleSheet() }

        AppearanceSection()

        Section {
            if let updates {
                @Bindable var updates = updates
                SettingRow(
                    title: Text("Updates"),
                    detail: Text(verbatim: UpdatesModel.lastCheckLine(updates.lastCheck))
                ) {
                    Button("Check for Updates…") { updates.checkForUpdates() }
                        .disabled(!updates.canCheck)
                }
                if updates.channels.canChoose(.stable) {
                    SwitchRow(title: Text("Get early versions"), isOn: $updates.getsEarlyVersions)
                }
            }
            SettingRow(title: Text("Something wrong?")) {
                Button("Report a Problem…") { ReportWindowController.show(model: model) }
            }
            SettingRow(title: Text(verbatim: AppVersion.nameAndVersion)) {
                Button("Source Code on GitHub") { NSWorkspace.shared.open(AboutPanel.sourceURL) }
            }
            SettingRow(title: Text("No longer need Lynk Key?")) {
                Button("Uninstall…") { actions?.confirmUninstall(in: NSApp.keyWindow) }
                    .disabled(actions == nil || actions?.isUninstalling == true)
            }
        } header: {
            Text("Help").chosenTypeface(.headline)
        }
    }

    private static func name(_ choice: LynkKeySettings.Advanced) -> Text {
        switch choice {
        case .off: Text("Off")
        case .consonantShortcuts: Text("f → ph, g → ng…")
        case .allowZFWJ: Text("Keep z, f, w, j")
        }
    }
}

private struct LoginRows: View {
    @State private var login = LoginStart()

    var body: some View {
        @Bindable var login = login
        SwitchRow(
            title: Text("Open at login"), detail: Text("Chooses the Lynk keyboard for you."),
            isOn: Binding(get: { login.isOn }, set: { login.set($0) })
        )
        .onReceive(
            NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
        ) { _ in login.reload() }
        SwitchRow(title: Text("Show this window at login"), isOn: $login.showsWindow)
            .disabled(!login.isOn)
    }
}

/// The typeface of Lynk Key's own windows (D25).
private struct AppearanceSection: View {
    @Environment(SettingsModel.self) private var model
    /// Empty until they are found.
    @State private var offered: [String] = []

    var body: some View {
        @Bindable var model = model
        let current = model.settings.installedTypeface
        Section {
            SettingRow(
                title: Text("Font"), detail: Text("Only in Lynk Key’s own windows.")
            ) {
                Picker("Font", selection: $model.settings.installedTypeface) {
                    Text("System Font").tag("")
                    Divider()
                    ForEach(TypefaceChoice.listed(offered, current: current), id: \.self) {
                        Text(verbatim: $0).tag($0)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 200, alignment: .trailing)
            }
            .task { offered = await Task.detached { Typeface.offered() }.value }
        } header: {
            Text("Appearance").chosenTypeface(.headline)
        }
    }
}

extension LynkKeySettings {
    /// `typeface`, or empty when it is no longer on this Mac: what the windows show.
    fileprivate var installedTypeface: String {
        get { Typeface(named: typeface).family ?? "" }
        set { typeface = newValue }
    }
}

/// Sets the typeface chosen in the settings, where a window of the app begins.
struct FollowsTypeface: ViewModifier {
    @Environment(SettingsModel.self) private var model

    func body(content: Content) -> some View {
        content.rootTypeface(Typeface(named: model.settings.typeface))
    }
}
