import AppKit
import LynkKeyShared
import SwiftUI

/// The app's one window, in three tabs: what everyone uses, the AI, and what few ever change.
/// Made of the system's own controls, which take on the look of the macOS they run on (D9).
struct MainWindow: View {
    enum Tab: String, CaseIterable, Identifiable {
        case home, ai, advanced
        var id: String { rawValue }
        var title: LocalizedStringResource {
            switch self {
            case .home: "Home"
            case .ai: "Writing with AI"
            case .advanced: "Advanced"
            }
        }
    }

    @State var tab: Tab = .home
    @Environment(\.inputMethodActions) private var actions
    nonisolated static let width: CGFloat = 560

    var body: some View {
        Form {
            TamperedBanner()
            NotEnabledBanner()
            switch tab {
            case .home: HomeTab { tab = .ai }
            case .ai: AITab()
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
        .sheet(isPresented: uninstalls) {
            if let actions { UninstallRemoveSheet(actions: actions) }
        }
    }

    /// A key-path binding, which SwiftUI may read off the main thread.
    private var uninstalls: Binding<Bool> {
        guard let actions else { return .constant(false) }
        @Bindable var bindable = actions
        return $bindable.uninstallSheetPresented
    }
}

/// The label of a row: an icon, a title and a line below it.
struct RowLabel: View {
    var glyph: LynkGlyph.Name?
    let title: Text
    var detail: Text?

    var body: some View {
        HStack(spacing: 10) {
            if let glyph { LynkGlyph(glyph, size: 20).frame(width: 24) }
            VStack(alignment: .leading, spacing: 2) {
                title
                if let detail { Subtitle(detail) }
            }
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
    @State private var isRight = true
    let openAI: () -> Void

    var body: some View {
        @Bindable var model = model
        let settings = model.settings
        Section {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $text)
                    .font(.title2)
                    .scrollContentBackground(.hidden)
                    .frame(height: 84)
                if text.isEmpty {
                    Text("Try typing here…")
                        .font(.title2)
                        .foregroundStyle(.tertiary)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
            .layoutProbe("firstRow")
            HStack(spacing: 10) {
                Picker("Typing Method", selection: $model.settings.typingMethod) {
                    ForEach(LynkKeySettings.TypingMethod.allCases, id: \.self) {
                        Text(verbatim: $0.title).tag($0)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                Spacer(minLength: 0)
                if isWorking {
                    ProgressView().controlSize(.small)
                } else if let note {
                    Label {
                        Text(note)
                    } icon: {
                        Image(systemName: isRight ? "checkmark" : "exclamationmark.triangle")
                    }
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
                Button(text.isEmpty ? "Try an Example" : "Correct") { Task { await correct() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(isWorking)
            }
        } header: {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 56, height: 56)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: "Lynk Key").font(.title2.weight(.semibold))
                    Subtitle(Text("Type Vietnamese and write better")).fontWeight(.regular)
                }
            }
            .padding(.leading, -4)
            .padding(.bottom, 6)
        }
        .onChange(of: text) { if !isWorking { note = nil } }

        Section {
            Toggle(isOn: $model.settings.pointsOutMistakes) {
                RowLabel(
                    glyph: .mistakes, title: Text("Point out my mistakes"),
                    detail: Text("Underlined as you write. Click a word to correct it."))
            }
            Toggle(isOn: $model.settings.suggestNext) {
                RowLabel(
                    glyph: .nextWords, title: Text("Suggest the next words"),
                    detail: Text("Press Tab to take them."))
            }
            Toggle(isOn: $model.settings.aiRefine) {
                RowLabel(
                    glyph: .selection, title: Text("Help with selected text"),
                    detail: Text("A button appears beside it. Or press ⌃⇧R."))
            }
        }

        Section {
            LabeledContent {
                Button("Change…", action: openAI)
            } label: {
                RowLabel(
                    glyph: settings.aiService == nil ? .thisMac : .service,
                    title: settings.aiService.map { Text("Using \($0.name)") }
                        ?? Text("Using the AI of this Mac"),
                    detail: settings.aiService == nil
                        ? Text("Free and private. Connect a service to translate and rewrite too.")
                        : Text("Corrects, rewrites, translates and writes for you."))
            }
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
            (isRight, note) = (true, count == 0 ? "No mistakes" : "\(count) fixed")
        case .failed(let problem): (isRight, note) = (false, problem.words)
        default: (isRight, note) = (false, RefineProblem.failed.words)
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
    @State private var usesOwnIcon = !SystemInputMenu().isVisible

    var body: some View {
        @Bindable var model = model
        Section {
            Picker("Place tone marks", selection: $model.settings.tonePlacement) {
                Text(verbatim: "hoà").tag(LynkKeySettings.TonePlacement.modern)
                Text(verbatim: "hòa").tag(LynkKeySettings.TonePlacement.classic)
            }
            .pickerStyle(.segmented)
            .layoutProbe("firstRow")
            Toggle(isOn: $model.settings.freeMarking) {
                RowLabel(
                    title: Text("Mark keys anywhere in the word"),
                    detail: Text(
                        "\(model.settings.typingMethod == .vni ? "tuong7" : "tuongw") gives \("tương")."
                    )
                )
            }
            Toggle(isOn: $model.settings.autoRestore) {
                RowLabel(
                    title: Text("Leave foreign words as typed"),
                    detail: Text("English words keep their letters."))
            }
            Toggle(isOn: $model.settings.addMarksToTypedWords) {
                RowLabel(
                    title: Text("Add marks to a finished word"),
                    detail: Text("Put the cursor after it and type the mark."))
            }
            Picker("Extra consonants", selection: $model.settings.advanced) {
                ForEach(LynkKeySettings.Advanced.allCases, id: \.self) { Self.name($0).tag($0) }
            }
        }

        Section {
            Toggle(isOn: $usesOwnIcon) {
                RowLabel(
                    title: Text("One icon in the menu bar"), detail: Text("Hides the one of macOS.")
                )
            }
            .onChange(of: usesOwnIcon) {
                usesOwnIcon ? SystemInputMenu().hide() : SystemInputMenu().show()
            }
            LabeledContent("Switch Vietnamese and English") {
                HStack(spacing: 8) {
                    ShortcutValue(reading: InputSourceShortcut.read())
                    Button("Change…") { SystemSettings.openKeyboard() }
                }
            }
        }

        Section {
            LabeledContent {
                Button("Choose App…") { isAddingRule = true }
            } label: {
                RowLabel(
                    title: Text("Wrong text in an app?"),
                    detail: Text("Try underlining while you type there."))
            }
            ForEach(model.settings.appRules) { rule in
                LabeledContent {
                    Button("Remove") { model.settings.removeRule(for: rule.bundleID) }
                } label: {
                    HStack(spacing: 10) {
                        AppIcon(bundleID: rule.bundleID, size: 24)
                        Text(verbatim: AppDirectory.name(for: rule))
                    }
                }
            }
        }
        .sheet(isPresented: $isAddingRule) { AddAppRuleSheet() }

        Section {
            if let updates {
                @Bindable var updates = updates
                LabeledContent {
                    Button("Check for Updates…") { updates.checkForUpdates() }
                        .disabled(!updates.canCheck)
                } label: {
                    RowLabel(
                        title: Text("Updates"),
                        detail: Text(verbatim: UpdatesModel.lastCheckLine(updates.lastCheck)))
                }
                if updates.channels.canChoose(.stable) {
                    Toggle("Get early versions", isOn: $updates.getsEarlyVersions)
                }
            }
            LabeledContent("Something wrong?") {
                Button("Report a Problem…") { ReportWindowController.show(model: model) }
            }
            LabeledContent {
                Button("Uninstall…") { actions?.confirmUninstall(in: NSApp.keyWindow) }
                    .disabled(actions == nil || actions?.isUninstalling == true)
            } label: {
                Text(verbatim: AppVersion.nameAndVersion)
            }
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
