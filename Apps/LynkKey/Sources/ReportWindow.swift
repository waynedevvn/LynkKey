import AppKit
import LynkKeyShared
import SwiftUI
import UniformTypeIdentifiers
import os

/// The problem report window's size (artboard ReportWindow).
enum ReportWindow {
    /// The artboard's width, fixed.
    static let width: CGFloat = 640
    /// Fits a 13-inch MacBook's screen with the menu bar and the Dock; the middle scrolls.
    static let defaultContentHeight: CGFloat = 760
    /// The bottom bar and a few rows of the form.
    static let minContentHeight: CGFloat = 420
}

/// "Report a Typing Problem" in a window of its own, one at a time, its draft kept while the
/// window is open. An AppKit window, not a SwiftUI `Window` scene: SwiftUI has no way to ask
/// before a window closes (`windowShouldClose(_:)`), and its scenes restore at the next
/// launch, which a draft kept in memory only (D8) must not.
@MainActor
final class ReportWindowController: NSWindowController, NSWindowDelegate {
    private static var shared: ReportWindowController?

    private let model: SettingsModel
    private(set) var draft = ReportDraft()
    private let host: NSHostingController<AnyView>
    /// From `present` until the window closes; a minimized window is open, not visible.
    private var isOpen = false

    /// Opens the window with a new draft, or brings the open one to the front.
    static func show(model: SettingsModel) {
        let controller = shared ?? ReportWindowController(model: model)
        shared = controller
        controller.present()
    }

    /// The open report, for `DebugCapture`.
    var report: ProblemReport { draft.report(settings: model.settings) }

    /// The open window's controller, for `DebugCapture`.
    static var current: ReportWindowController? {
        shared?.isOpen == true ? shared : nil
    }

    private init(model: SettingsModel) {
        self.model = model
        host = NSHostingController(rootView: AnyView(EmptyView()))
        let window = Self.makeWindow(host: host)
        super.init(window: window)
        window.delegate = self
    }

    /// The window around `host`. Its size limits come from the root view's frame: the hosting
    /// controller sets the window's `contentMinSize` and `contentMaxSize` from its
    /// `sizingOptions` and overwrites any value set on the window. Its size at opening comes
    /// from `defaultContentSize`, not from the form's ideal size.
    static func makeWindow(host: NSHostingController<AnyView>) -> NSWindow {
        host.sizingOptions = [.minSize, .maxSize]
        let window = NSWindow(
            contentRect: NSRect(
                x: 0, y: 0, width: ReportWindow.width, height: ReportWindow.defaultContentHeight),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: true)
        window.title = String(localized: "Report a Typing Problem")
        window.isRestorable = false
        window.isReleasedWhenClosed = false
        // A resizable window goes full screen by default; this one has a fixed width.
        window.collectionBehavior.insert(.fullScreenNone)
        window.contentViewController = host
        return window
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func present() {
        guard let window else { return }
        if !isOpen {
            isOpen = true
            draft = ReportDraft()
            host.rootView = rootView(draft)
            window.setContentSize(Self.defaultContentSize(on: NSScreen.main))
            window.center()
            draft.start()
        }
        showWindow(nil)
        window.makeKeyAndOrderFront(nil)
    }

    private func rootView(_ draft: ReportDraft) -> AnyView {
        var view = AnyView(
            ReportView(draft: draft) { [weak self] in self?.window?.performClose(nil) }
                .modifier(FollowsTypeface())
                .environment(model))
        #if DEBUG
            view = AnyView(view.environment(\.layoutProbe, DebugCapture.probe))
        #endif
        return view
    }

    /// `ReportWindow.defaultContentHeight`, less on a screen too short for it.
    static func defaultContentSize(on screen: NSScreen?) -> NSSize {
        var height = ReportWindow.defaultContentHeight
        if let screen {
            let titleBar = NSWindow.frameRect(forContentRect: .zero, styleMask: [.titled]).height
            height = min(height, screen.visibleFrame.height - titleBar)
        }
        return NSSize(width: ReportWindow.width, height: max(height, ReportWindow.minContentHeight))
    }

    // MARK: Closing

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        // The question is already up.
        guard sender.attachedSheet == nil else { return false }
        switch draft.state.closeDecision {
        case .close:
            return true
        case .askToDiscard:
            let alert = Self.discardAlert()
            alert.beginSheetModal(for: sender) { [weak self] response in
                guard response == .alertSecondButtonReturn else { return }
                self?.window?.close()
            }
            return false
        }
    }

    func windowWillClose(_ notification: Notification) {
        isOpen = false
        draft.stopReading()
    }

    /// "Discard this report?" (artboard ReportWindowDiscard): "Keep Writing" first, as the
    /// default button; "Discard" second.
    static func discardAlert() -> NSAlert {
        let alert = NSAlert()
        alert.messageText = String(localized: "Discard this report?")
        alert.informativeText = String(
            localized:
                "You haven’t opened this report on GitHub. If you close the window, what you wrote will be lost."
        )
        alert.addButton(
            withTitle: String(
                localized: "Keep Writing",
                comment: "Alert before closing an unsent problem report: keep the window open."))
        let discard = alert.addButton(
            withTitle: String(
                localized: "Discard",
                comment: "Alert before closing an unsent problem report: close and lose it."))
        discard.hasDestructiveAction = true
        return alert
    }
}

/// The window's content (artboard ReportWindow and its states): the form scrolls, the
/// bottom bar stays.
struct ReportView: View {
    @Bindable var draft: ReportDraft
    let close: () -> Void
    @Environment(SettingsModel.self) private var model

    private var ui: SystemUINames { SystemUINames.system() }
    private var fields: ReportFields { draft.state.fields }
    private var isReading: Bool { draft.diagnostics == nil }

    private var report: ProblemReport { draft.report(settings: model.settings) }

    var body: some View {
        let report = report
        let plan = report.openPlan(maxLength: draft.maxURLLength)
        VStack(spacing: 0) {
            Form {
                Section {
                    hint
                } header: {
                    intro
                }
                appSection
                exampleSection(report)
                diagnosticsSection
            }
            .formStyle(.grouped)
            Divider()
            buttonBar(report, plan: plan)
        }
        // The window's size limits (`ReportWindowController.makeWindow`).
        .frame(
            minWidth: ReportWindow.width, maxWidth: ReportWindow.width,
            minHeight: ReportWindow.minContentHeight, maxHeight: .infinity)
    }

    // MARK: Form

    /// When data leaves the Mac (D8), and the issue search in the browser (N2).
    private var intro: some View {
        var text = AttributedString(
            localized:
                "When you open GitHub, Lynk sends what’s in this window to GitHub to fill in the report page. The report becomes public only after you read it over and send it yourself on that page.",
            comment: "Opening text of the problem report window.")
        var link = AttributedString(
            localized: "See reports others have filed",
            comment:
                "Problem report window: link to the search of existing issues, after the opening text."
        )
        link.link = ProblemReport.issueSearchURL
        text += AttributedString(" ")
        text += link
        return Text(text)
            .typeface(.body)
            .fontWeight(.regular)
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// D37's way out for an app that cannot select Lynk Key.
    private var hint: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "info.circle")
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Can’t select Lynk in an app?")
                    .fontWeight(.semibold)
                    .chosenTypeface(.body, weight: .semibold)
                Subtitle(Self.logOutHint(logOut: ui.logOut))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var appSection: some View {
        Section {
            ReportRow("App") {
                Picker("App", selection: $draft.state.fields.appID) {
                    ForEach(draft.choices) { app in
                        Label {
                            Text(verbatim: app.name)
                        } icon: {
                            Image(nsImage: Self.icon(of: app))
                        }
                        .tag(Optional(app.bundleID))
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .fixedSize()
            }
            ReportRow("Website") {
                ReportTextField(
                    "Website", text: $draft.state.fields.website, prompt: Text("Optional"))
            }
            ReportRow("Problem") {
                Picker("Problem", selection: $draft.state.fields.kind) {
                    ForEach(ProblemReport.Kind.allCases) { kind in
                        Text(verbatim: kind.title).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .modifier(FlexibleSegments())
            }
        }
    }

    /// "Example": three fields, the main evidence of a typing problem.
    private func exampleSection(_ report: ProblemReport) -> some View {
        Section {
            ReportRow("Keys typed") {
                // The artboard's sample, typed in Telex: the same in every language.
                ReportTextField(
                    "Keys typed", text: $draft.state.fields.keys,
                    prompt: Text(verbatim: "tieengs Vieetj")
                )
                .font(.body.monospaced())
            }
            ReportRow("Text that came out") {
                ReportTextField("Text that came out", text: $draft.state.fields.got)
            }
            ReportRow("Correct text") {
                ReportTextField("Correct text", text: $draft.state.fields.expected)
            }
        } header: {
            VStack(alignment: .leading, spacing: 2) {
                Text("Example").chosenTypeface(.headline)
                Subtitle(
                    Text(
                        "A short stretch where it happened: the keys you pressed, the text that came out and the text that should have come out."
                    )
                )
                .fontWeight(.regular)
            }
        } footer: {
            Subtitle(
                Text(
                    "\(Text("Included").fontWeight(.semibold)): \(report.includedLine). Only what’s shown in this window is sent.",
                    comment:
                        "Problem report window, under the examples. First %@ = “Included”, second %@ = the items, e.g. macOS 27.2 · Lynk 0.1.0 · Telex."
                )
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            // Capture check (h).
            .layoutProbe("reportIncluded")
        }
    }

    /// The app's icon at menu size; the generic app icon when its bundle is not found.
    static func icon(of app: ReportedApp) -> NSImage {
        let url =
            app.url ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleID)
        let icon =
            url.map { NSWorkspace.shared.icon(forFile: $0.path) }
            ?? NSWorkspace.shared.icon(for: .application)
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }

    /// "Lynk Key’s Errors on This Mac": each row shows what the issue gets from it.
    private var diagnosticsSection: some View {
        Section {
            if let diagnostics = draft.diagnostics {
                logRow(diagnostics)
                crashRow(diagnostics)
            } else {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Reading Lynk’s error log and crash reports…")
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Lynk’s Errors on This Mac").chosenTypeface(.headline)
        } footer: {
            Subtitle(
                Text(
                    "The log has only Lynk’s event names and error codes, not what you type or the apps you use."
                )
            )
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func logRow(_ diagnostics: ReportDiagnostics) -> some View {
        if let sentence = diagnostics.logSentence {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Lynk’s Error Log")
                    Subtitle(Text(verbatim: sentence))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                if diagnostics.logState == .timedOut {
                    Button("Read Again") { draft.readDiagnostics() }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: $draft.state.fields.sendsFaults) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lynk’s Error Log")
                        Subtitle(Text(verbatim: diagnostics.logSummary))
                    }
                }
                .toggleStyle(.checkbox)
                ReportLogList(diagnostics: diagnostics)
            }
        }
    }

    @ViewBuilder
    private func crashRow(_ diagnostics: ReportDiagnostics) -> some View {
        if let crashes = diagnostics.crashText() {
            Toggle(isOn: $draft.state.fields.sendsCrashes) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Input Method Quit Unexpectedly")
                    Subtitle(Text(verbatim: crashes))
                }
            }
            .toggleStyle(.checkbox)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("Input Method Quit Unexpectedly")
                Subtitle(Text(verbatim: ReportDiagnostics.noCrashSentence))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: Bottom bar

    /// The bottom bar's line; the raw value names its capture probe.
    private enum BarStatus: String {
        case reading, long
        case tooLong = "toolong"
        case opened
    }

    private func barStatus(_ plan: ProblemReport.OpenPlan) -> BarStatus? {
        if isReading { return .reading }
        if draft.state.isOpenedOnGitHub { return .opened }
        switch plan {
        case .open: return nil
        case .copyLogThenOpen: return .long
        case .copyReportThenOpen: return .tooLong
        }
    }

    private func buttonBar(_ report: ProblemReport, plan: ProblemReport.OpenPlan) -> some View {
        let status = barStatus(plan)
        return VStack(alignment: .leading, spacing: 10) {
            if let status {
                // A new line per state, so the probe of the line before goes away with it.
                statusLine(status).id(status)
            }
            HStack(spacing: 8) {
                Button("Copy Report") { copy(report) }
                    .disabled(isReading)
                Spacer()
                if status == .opened {
                    Button("Reopen on GitHub") { open(plan) }
                    Button("Close", action: close)
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button {
                        open(plan)
                    } label: {
                        switch status {
                        case .long: Text("Copy Log and Open GitHub")
                        case .tooLong: Text("Copy Report and Open GitHub")
                        default: Text("Open on GitHub")
                        }
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(isReading || draft.chosen == nil)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.bar)
        // Capture check (h): the bar is inside the window.
        .layoutProbe("reportButtonBar")
    }

    private func statusLine(_ status: BarStatus) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            switch status {
            case .reading:
                ProgressView()
                    .controlSize(.small)
                Text("Lynk can open GitHub or copy the report once it has read the log.")
            case .long:
                Image(systemName: "info.circle")
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text(
                    "This report is too long for GitHub to fill in. When opening GitHub, Lynk copies the error log to the clipboard, replacing what’s there, so you can paste it into the “Lynk’s error log” field."
                )
            case .tooLong:
                Image(systemName: "info.circle")
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text(
                    "This report is too long for GitHub to fill in, even without the log. When opening GitHub, Lynk copies the whole report to the clipboard, replacing what’s there, so you can paste it into the report page."
                )
            case .opened:
                Image(systemName: "checkmark.circle")
                    .foregroundStyle(.green)
                    .accessibilityHidden(true)
                Text(
                    "Opened the report page on GitHub. This window keeps what you wrote until you close it."
                )
            }
        }
        .typeface(.callout)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        // Capture check (h): the line of each state shows.
        .layoutProbe("reportStatus-\(status.rawValue)")
    }

    // MARK: Actions

    private func copy(_ report: ProblemReport) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(report.plainText, forType: .string)
    }

    /// Opens the issue in the browser (`ProblemReport.openPlan`); the window stays.
    private func open(_ plan: ProblemReport.OpenPlan) {
        let url: URL
        switch plan {
        case .open(let full):
            url = full
        case .copyLogThenOpen(let text, let next), .copyReportThenOpen(let text, let next):
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
            url = next
        }
        // The URL carries the report text: never logged.
        if NSWorkspace.shared.open(url) {
            draft.state.markOpenedOnGitHub()
        } else {
            Logger.app.error("event=report-open-failed")
        }
    }

    /// The hint's second line, drawn as `EnableStep.logOutHint`.
    static func logOutHint(logOut: String) -> Text {
        Text(
            "That app may still keep an old list of input sources. Log out (\(Image(systemName: "applelogo")) › \(logOut)) and log back in once, then try again; quitting and reopening the app isn’t enough. If it still happens, send a report below."
        )
    }
}

/// The merged log lines the issue gets, in four columns: time, source, message, count.
struct ReportLogList: View {
    let diagnostics: ReportDiagnostics

    var body: some View {
        let lines = diagnostics.logLines.prefix(ReportDiagnostics.sentLineLimit)
        let format = ReportDiagnostics.formatter("dd/MM HH:mm", .current)
        VStack(alignment: .leading, spacing: 0) {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 2) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    GridRow {
                        Text(verbatim: format.string(from: line.newest))
                        Text(verbatim: line.sourceLabel())
                        Text(verbatim: line.message)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(verbatim: line.countLabel ?? "")
                            .foregroundStyle(.secondary)
                            .gridColumnAlignment(.trailing)
                    }
                }
            }
            if let older = diagnostics.olderLineCount {
                Text(
                    "+\(older) older lines",
                    comment:
                        "Problem report window, end of Lynk’s error log. %lld = merged lines left out."
                )
                .foregroundStyle(.secondary)
                .padding(.top, 2)
            }
        }
        .font(.system(.caption, design: .monospaced))
        .textSelection(.enabled)
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quinary, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: diagnostics.logText() ?? ""))
    }
}

/// A row of the report form as the artboard draws it: the label in a fixed column, the
/// control from the same left edge on every row. The grouped `Form`'s own row layout puts
/// the control at the trailing edge and right-aligns text fields.
struct ReportRow<Content: View>: View {
    let label: LocalizedStringKey
    let content: Content

    /// The artboard's label column.
    static var labelWidth: CGFloat { 104 }

    init(_ label: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .frame(width: Self.labelWidth, alignment: .leading)
                // The control carries the same label.
                .accessibilityHidden(true)
            content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A text field of the report form: bordered, text from the leading edge.
struct ReportTextField: View {
    let title: LocalizedStringKey
    @Binding var text: String
    var prompt: Text?

    init(_ title: LocalizedStringKey, text: Binding<String>, prompt: Text? = nil) {
        self.title = title
        _text = text
        self.prompt = prompt
    }

    var body: some View {
        TextField(title, text: $text, prompt: prompt)
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.leading)
    }
}
