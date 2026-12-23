import AppKit
import Carbon
import LynkKeyShared
import SwiftUI

// The onboarding window (D14; docs/internal/UI.md "Onboarding" and its artboards): a sidebar
// with the app icon, the name and the three steps, and the current step on the right.

@MainActor
enum OnboardingScene {
    nonisolated static let id = "onboarding"
    /// The window, title bar included (mockup).
    static let size = CGSize(width: 720, height: 500)
    /// The hidden title bar still counts as top safe area, and SwiftUI adds it to the
    /// window's size; its height differs between macOS versions.
    static let titleBarHeight: CGFloat = {
        let content = NSRect(x: 0, y: 0, width: 100, height: 100)
        return NSWindow.frameRect(forContentRect: content, styleMask: [.titled, .closable]).height
            - content.height
    }()

    /// Distance from the window's top edge, turned into one from the safe area's.
    static func belowTitleBar(_ top: CGFloat) -> CGFloat { max(0, top - titleBarHeight) }
}

struct OnboardingWindow: View {
    @Environment(OnboardingFlow.self) private var flow
    @Environment(\.controlActiveState) private var activeState

    var body: some View {
        // Not NavigationSplitView: the steps are not a selectable list.
        HStack(spacing: 0) {
            // 229 + the 1 pt divider: the content starts at 230, as in the mockup.
            OnboardingSidebar()
                .frame(width: 229)
                .frame(maxHeight: .infinity)
                .background { SidebarMaterial().ignoresSafeArea() }
                .layoutProbe("onbSidebar")
            Divider().ignoresSafeArea()
            OnboardingStepView()
        }
        .frame(
            width: OnboardingScene.size.width,
            height: OnboardingScene.size.height - OnboardingScene.titleBarHeight
        )
        .onAppear { flow.start() }
        // Step 1 rechecks whenever the user comes back to the window.
        .onChange(of: activeState) { _, state in
            if state == .key { flow.refresh() }
        }
        .onReceive(
            DistributedNotificationCenter.default().publisher(
                for: Notification.Name(kTISNotifyEnabledKeyboardInputSourcesChanged as String))
        ) { _ in
            flow.refresh()
        }
        .onReceive(
            DistributedNotificationCenter.default().publisher(
                for: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String))
        ) { _ in
            flow.refresh()
        }
    }
}

// MARK: - Sidebar

struct OnboardingSidebar: View {
    @Environment(OnboardingFlow.self) private var flow

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
                Text(verbatim: "Lynk Key")
                    .font(.system(size: 17, weight: .bold))
            }
            .layoutProbe("onbAppName")

            VStack(alignment: .leading, spacing: 18) {
                ForEach(OnboardingFlow.Step.allCases, id: \.self) { step in
                    StepRow(step: step, state: flow.state(of: step))
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Setup steps"))
            .layoutProbe("onbSteps")

            Spacer(minLength: 0)

            Hint(Text("Lynk Key doesn’t need permission to control your Mac."))
        }
        // Mockup: 16 pt inset, the 12 pt traffic lights, then 22 pt to the app name.
        .padding(.top, OnboardingScene.belowTitleBar(50))
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// The system's sidebar material (behind-window vibrancy), as in a sidebar.
struct SidebarMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// One step in the sidebar: a 24 pt circle (check when done, number otherwise), the
/// step's name (semibold when current) and a hint.
struct StepRow: View {
    let step: OnboardingFlow.Step
    let state: OnboardingFlow.StepState

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            StepBadge(number: step.rawValue, state: state)
            VStack(alignment: .leading, spacing: 1) {
                Text(step.sidebarTitle)
                    .font(.system(size: 13, weight: state == .current ? .semibold : .regular))
                    .foregroundStyle(.primary)
                Hint(step.sidebarHint)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Step \(step.rawValue): \(Text(step.sidebarTitle))"))
        .accessibilityValue(state.spoken)
        .accessibilityAddTraits(state == .current ? [.isStaticText, .isSelected] : .isStaticText)
    }
}

struct StepBadge: View {
    let number: Int
    let state: OnboardingFlow.StepState

    var body: some View {
        ZStack {
            switch state {
            case .done:
                Circle().fill(Color.green)
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
            case .current:
                Circle().fill(Color.accentColor)
                Text(verbatim: "\(number)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
            case .pending:
                Circle().fill(.fill)
                Text(verbatim: "\(number)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 24, height: 24)
        .accessibilityHidden(true)
    }
}

extension OnboardingFlow.Step {
    var sidebarTitle: LocalizedStringResource {
        switch self {
        case .oldInputMethods: "Check Other Input Methods"
        case .enable: "Turn On Lynk Key"
        case .typing: "Choose a Typing Method"
        }
    }

    var sidebarHint: Text {
        switch self {
        case .oldInputMethods: Text("So marks aren’t typed twice")
        case .enable: Text("Add to input sources")
        case .typing: Text("Try it right away")
        }
    }
}

extension OnboardingFlow.StepState {
    var spoken: Text {
        switch self {
        case .done: Text("Completed")
        case .current: Text("In progress")
        case .pending: Text("Not started")
        }
    }
}

// MARK: - Steps

struct OnboardingStepView: View {
    @Environment(OnboardingFlow.self) private var flow

    var body: some View {
        Group {
            if flow.needsMoveToApplications {
                MoveToApplicationsStep()
            } else {
                switch flow.step {
                case .oldInputMethods: ConflictStep()
                case .enable: EnableStep()
                case .typing: TypingStep()
                }
            }
        }
        // No side margin: `StepLayout` puts it inside the scroll area.
        .padding(.top, OnboardingScene.belowTitleBar(40))
        .padding(.bottom, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { SettingsColors.page.ignoresSafeArea() }
        .layoutProbe("onbDetail")
    }
}

/// Title, subtitle, content, then the buttons at the bottom right. Everything but the buttons
/// scrolls when taller than the window (a long note, a large text size), so nothing runs out
/// of the window or under the buttons.
struct StepLayout<Content: View, Buttons: View>: View {
    /// Names the layout probes, so a step leaving the window can still report.
    let step: OnboardingFlow.Step
    /// Names step 2's screens' probes apart (`onbTitle-2.waiting`), so a screen that
    /// disappears does not clear the frames of the one that replaced it.
    var screen: String = ""
    let title: Text
    let subtitle: Text
    @ViewBuilder var content: Content
    @ViewBuilder var buttons: Buttons

    @State private var contentHeight: CGFloat = 0
    @State private var viewportHeight: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        title
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.primary)
                            .accessibilityAddTraits(.isHeader)
                            .layoutProbe("onbTitle-\(step.rawValue)\(screen)")
                        // Mockup line height 1.5: 19.5 pt per line.
                        subtitle
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .lineSpacing(3.5)
                            .padding(.vertical, 1.75)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    content
                }
                // Margin inside the scroll area, so the scroll bar sits at the window's edge (D9).
                .padding(.horizontal, Self.sideMargin)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.height
                } action: {
                    contentHeight = $0
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.height
            } action: {
                viewportHeight = $0
            }
            // Only when something is scrolled out of sight; edge to edge.
            if contentHeight > viewportHeight + 0.5 {
                Divider()
                    .layoutProbe("onbDivider-\(step.rawValue)\(screen)")
                    .padding(.top, 8)
            }
            HStack(spacing: 10) {
                Spacer(minLength: 0)
                buttons
            }
            .settingsButton()
            .layoutProbe("onbButtons-\(step.rawValue)\(screen)")
            .padding(.horizontal, Self.sideMargin)
            .padding(.top, 18)
        }
    }

    /// The detail pane's side margin (artboards: 36).
    static var sideMargin: CGFloat { 36 }
}

/// A card as on the Settings pages, with 16 pt padding and 12 pt between items.
struct OnboardingCard<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        SettingsCard(padding: 16) {
            VStack(alignment: .leading, spacing: spacing) { content }
        }
    }
}

// MARK: Before step 1

/// "Move Lynk Key to %@" (artboard OnboardingMoveToApplications; D37), for a copy that is not
/// the owner copy while nothing is installed. Its probes are named as a screen of step 1
/// (`onbTitle-1.move`), since it shows before that step.
struct MoveToApplicationsStep: View {
    @Environment(OnboardingFlow.self) private var flow
    private var ui: SystemUINames { SystemUINames.system() }

    var body: some View {
        StepLayout(
            step: .oldInputMethods, screen: ".move",
            title: Text("Move Lynk Key to \(ui.applications)"),
            subtitle: Text(
                "The \(ui.applications) folder doesn’t have this copy of Lynk Key yet, so Lynk Key hasn’t installed its input method."
            )
        ) {
            OnboardingCard(spacing: 10) {
                NumberedLine(number: 1, text: Text("Click **Quit Lynk Key**."))
                NumberedLine(
                    number: 2, text: Text("Drag Lynk Key to the **\(ui.applications)** folder."))
                NumberedLine(
                    number: 3, text: Text("Open Lynk Key from the **\(ui.applications)** folder."))
            }
            .layoutProbe("onbCard-1.move")
        } buttons: {
            Button("Open \(ui.applications) Folder") { flow.openApplicationsFolder() }
            Button("Quit Lynk Key") { flow.quit() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }
}

// MARK: Step 1

struct ConflictStep: View {
    @Environment(OnboardingFlow.self) private var flow

    var body: some View {
        let names = flow.conflicts.map(\.name).formatted(.list(type: .and))
        StepLayout(
            step: .oldInputMethods, title: Text("Turn Off Other Input Methods"),
            subtitle: Text(
                "Running now: \(names). When two input methods run at the same time, marks are added twice and the text comes out wrong."
            )
        ) {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(flow.conflicts) { app in
                    ConflictCard(app: app)
                        .layoutProbe(app == flow.conflicts.first ? "onbCard-1" : "onbCard-1-more")
                }
                Hint(Text("Lynk Key checks again when you come back to this window."))
            }
        } buttons: {
            Button("Skip") { flow.skip() }
                .accessibilityHint(Text("Continue while the other input method is still running"))
            Button("Check Again") { flow.recheck() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }
}

struct ConflictCard: View {
    let app: DetectedInputMethod

    var body: some View {
        OnboardingCard {
            HStack(spacing: 12) {
                OtherAppIcon(bundleID: app.bundleID, name: app.name)
                Text(verbatim: app.name)
                    .font(.system(size: 13, weight: .semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if app.isRunning {
                    RunningChip()
                }
            }
            .accessibilityElement(children: .combine)
            // Mockup line height 1.7: about 22 pt per line.
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(app.quitSteps.enumerated()), id: \.offset) { index, line in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: "\(index + 1).")
                            .monospacedDigit()
                        Text(verbatim: line)
                            .lineSpacing(6)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.system(size: 13))
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.vertical, 3)
            .padding(.leading, 4)
        }
    }
}

/// "Running": a capsule on the system orange tint.
struct RunningChip: View {
    var body: some View {
        StatusChip(text: Text("Running"), tint: .orange)
    }
}

/// A status capsule on a system color's light tint ("Running" orange).
struct StatusChip: View {
    let text: Text
    let tint: Color

    var body: some View {
        text
            .font(.system(size: 12))
            .foregroundStyle(.primary)
            .padding(.horizontal, 9)
            .frame(height: 22)
            .background(tint.quaternary, in: Capsule())
    }
}

/// Another app's icon (32 pt) from Launch Services, or its initial on a system fill.
struct OtherAppIcon: View {
    let bundleID: String
    let name: String

    var body: some View {
        Group {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
            } else {
                Text(verbatim: String(name.prefix(1)))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.fill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .frame(width: 32, height: 32)
        .accessibilityHidden(true)
    }
}

// MARK: Step 2

/// Step 2, one `StepLayout` per `OnboardingFlow.EnableScreen` (docs/internal/UI.md
/// "Onboarding"). The first card of each is the `onbCard-2` probe.
struct EnableStep: View {
    @Environment(OnboardingFlow.self) private var flow
    @Environment(\.inputMethodActions) private var actions
    private var ui: SystemUINames { SystemUINames.system() }

    var body: some View {
        switch flow.enableScreen {
        case .ready: ready
        case .waiting: waiting
        case .done: done
        case .notEnabled: notEnabled
        case .error: installError
        }
    }

    private var addedSubtitle: Text {
        Text(
            "Lynk Key will be added to your macOS input sources, next to the keyboard you use now.")
    }

    // Before the click.
    private var ready: some View {
        StepLayout(
            step: .enable, screen: ".ready", title: Text("Turn On Lynk Key"),
            subtitle: addedSubtitle
        ) {
            OnboardingCard {
                Text("Once it’s on, you’ll see")
                    .font(.system(size: 13, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 12) {
                    InputModeBadge()
                        .fill(.primary, style: FillStyle(eoFill: true))
                        .frame(width: 22, height: 16)
                        .accessibilityHidden(true)
                    Text("A V icon in the menu bar while you type Vietnamese")
                        .font(.system(size: 13))
                }
                ShortcutLine(reading: flow.shortcut, englishLayout: flow.englishLayout)
            }
            .layoutProbe("onbCard-2.ready")
            // Title and sentence across the card; the note and the picture of macOS's
            // dialog side by side under them, so the card is as tall as the picture.
            OnboardingCard(spacing: 6) {
                Text("When you click “Turn On Lynk Key”")
                    .font(.system(size: 13, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(
                    "\(ui.systemSettings) will quit, reopen, and ask whether to turn on Lynk Key. Click **\(ui.allow)**."
                )
                .font(.system(size: 13))
                .fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .center, spacing: 16) {
                    Hint(
                        Text(
                            "macOS asks because an input method receives every key you type. Lynk Key’s input method can’t go online."
                        )
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                    AllowDialogIllustration()
                }
            }
            if !flow.otherSources.isEmpty {
                OtherSourcesNote(names: flow.otherSources)
            }
        } buttons: {
            Button("Turn On Lynk Key") { Task { await flow.turnOnAndTry() } }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }

    // While `enable()` waits for the click.
    private var waiting: some View {
        StepLayout(
            step: .enable, screen: ".waiting", title: Text("Turn On Lynk Key"),
            subtitle: addedSubtitle
        ) {
            OnboardingCard {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                                .accessibilityHidden(true)
                            Text("Waiting for you to click \(ui.allow)")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        Text(
                            "The dialog is in the \(ui.systemSettings) window. Click **\(ui.allow)** and Lynk Key moves on to the next step."
                        )
                        .font(.system(size: 13))
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // A status for VoiceOver: one element that says what it waits for.
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.updatesFrequently)
                    AllowDialogIllustration()
                }
            }
            .layoutProbe("onbCard-2.waiting")
            Hint(Text("Don’t see the dialog, or chose \(ui.dontAllow)? Click Try Again."))
        } buttons: {
            Button("Try Again") { Task { await flow.turnOnAndTry() } }
        }
        .onAppear {
            AccessibilityNotification.Announcement(
                String(localized: "Waiting for you to click \(ui.allow)")
            ).post()
        }
    }

    /// A fresh login fixes an app that still cannot select Lynk Key (D37). The Apple menu is the
    /// SF Symbol `applelogo`: the private-use glyph U+F8FF is missing from most fonts.
    static func logOutHint(logOut: String) -> Text {
        Text(
            "If an app can’t select Lynk Key yet, log out (\(Image(systemName: "applelogo")) › \(logOut)) and log back in once."
        )
    }

    /// Plain-text form of the same catalog entry (symbol left out), for tests.
    static func logOutHintPlain(logOut: String) -> String {
        String(
            format: String(
                localized:
                    "If an app can’t select Lynk Key yet, log out (%@ › %@) and log back in once."
            ), "", logOut)
    }

    // `.enabled`.
    private var done: some View {
        StepLayout(
            step: .enable, screen: ".done", title: Text("Lynk Key Is On"),
            subtitle: Text("“\(ui.lynkKeyInputSource)” is now in your macOS input sources.")
        ) {
            OnboardingCard {
                HStack(alignment: .top, spacing: 12) {
                    ListBadge(kind: .done, size: 28)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Choose Lynk Key to type Vietnamese")
                            .font(.system(size: 13, weight: .semibold))
                            .accessibilityAddTraits(.isHeader)
                        ChooseLynkKeyLine(reading: flow.shortcut, englishLayout: flow.englishLayout)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .layoutProbe("onbCard-2.done")
            Hint(Self.logOutHint(logOut: ui.logOut))
        } buttons: {
            Button("Continue") { flow.next() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }

    // `.notEnabled` or `.notListed`.
    private var notEnabled: some View {
        StepLayout(
            step: .enable, screen: ".failed", title: Text("Couldn’t Turn On Lynk Key"),
            subtitle: Text(
                "macOS hasn’t added Lynk Key to your input sources. The dialog may not have appeared, or the request was declined."
            )
        ) {
            OnboardingCard(spacing: 10) {
                NumberedLine(
                    number: 1,
                    text: Text(
                        "Click **Try Again**, then click **\(ui.allow)** when \(ui.systemSettings) asks."
                    ))
                NumberedLine(
                    number: 2,
                    text: Text(
                        "Or add it yourself: \(ui.inputSourcesPath) › **\(ui.edit)** › **+** › \(ui.vietnamese) › **Lynk Key**, then click **\(ui.add)**."
                    ))
                NumberedLine(
                    number: 3,
                    text: Text(
                        "If Lynk Key isn’t in that list, log out and log back in once (\(Image(systemName: "applelogo")) › **\(ui.logOut)**), then open Lynk Key again."
                    ))
            }
            .layoutProbe("onbCard-2.failed")
        } buttons: {
            Button("Open \(ui.systemSettings)") { flow.openSystemSettings() }
            Button("Try Again") { Task { await flow.turnOnAndTry() } }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }

    // `.error`: any install error, including a wrong signature of the installed copy (D37).
    private var installError: some View {
        StepLayout(
            step: .enable, screen: ".error", title: Text("Couldn’t Install Lynk Key"),
            subtitle: Text(
                "Lynk Key’s input method on this Mac can’t be used yet: it couldn’t be copied to this Mac, or it was replaced after it was installed."
            )
        ) {
            OnboardingCard(spacing: 10) {
                NumberedLine(number: 1, text: Text("Click **Reinstall**."))
                NumberedLine(
                    number: 2,
                    text: Text(
                        "If it still fails, download Lynk Key again, drag it to the **\(ui.applications)** folder, then open it again."
                    ))
            }
            .layoutProbe("onbCard-2.error")
            if let detail = flow.errorDetail {
                // Selectable, to copy into a report.
                VStack(alignment: .leading, spacing: 2) {
                    Hint(Text("Details"))
                    Text(verbatim: detail)
                        .font(.system(size: 12))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        } buttons: {
            Button("Reinstall") {
                Task {
                    await flow.reinstall()
                    // The Settings window's banner follows now, not at the next activation.
                    actions?.checkInstalled()
                }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(flow.isReinstalling)
        }
    }
}

/// A round badge, 22 pt, as in the artboards' lists: a number on a gray fill (a step in
/// a list), on the accent color (the step to do now), or a check on green (done).
struct ListBadge: View {
    enum Kind {
        case number(Int)
        case current(Int)
        case done
    }
    let kind: Kind
    var size: CGFloat = 22

    var body: some View {
        ZStack {
            switch kind {
            case .number(let n):
                Circle().fill(.fill)
                Text(verbatim: "\(n)").font(.system(size: 12, weight: .bold)).foregroundStyle(
                    .primary)
            case .current(let n):
                Circle().fill(Color.accentColor)
                Text(verbatim: "\(n)").font(.system(size: 12, weight: .bold)).foregroundStyle(
                    .white)
            case .done:
                Circle().fill(Color.green)
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.5, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// One numbered line of a card (badge and text).
struct NumberedLine: View {
    let number: Int
    let text: Text
    var isCurrent = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ListBadge(kind: isCurrent ? .current(number) : .number(number))
            text
                .font(.system(size: 13))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Step \(number)"))
        .accessibilityValue(text)
    }
}

/// A small picture of macOS's "Allow … to enable …?" dialog in its own wording, so the user
/// knows what to look for; hidden from VoiceOver. Drawn like the real dialog on macOS 27.2
/// (docs/internal/research/InputMethodInstall.md section 2.1).
struct AllowDialogIllustration: View {
    /// The dialog's own words, in the system's language (D38).
    private let ui = SystemUINames.system()

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: ui.allowDialogTitle(app: "Lynk Key"))
                .font(.system(size: 10.5, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: ui.allowDialogBody)
                .font(.system(size: 9.5))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 5) {
                Text(verbatim: ui.dontAllow)
                    .font(.system(size: 9.5, weight: .medium))
                    .frame(maxWidth: .infinity, minHeight: 22)
                    .background(.fill.tertiary, in: Capsule())
                Text(verbatim: ui.allow)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 22)
                    .background(Color.accentColor, in: Capsule())
            }
            .padding(.top, 4)
        }
        .multilineTextAlignment(.leading)
        .padding(.horizontal, 15)
        .padding(.top, 14)
        .padding(.bottom, 13)
        .frame(width: 196, alignment: .leading)
        .background(
            Color(nsColor: .windowBackgroundColor),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.separator))
        .shadow(radius: 12, y: 8)
        .accessibilityHidden(true)
    }
}

/// How to choose Lynk Key, with the real shortcut as keycaps when it can be read (N5; artboards
/// OnboardingEnableDone, OnboardingEnableDoneNoShortcut).
struct ChooseLynkKeyLine: View {
    let reading: InputSourceShortcut.Reading
    let englishLayout: String?
    private let ui = SystemUINames.system()

    /// The sentence with `ShortcutSentence.marker` where the shortcut goes.
    static func sentence(englishLayout: String?) -> String {
        let marker = ShortcutSentence.marker
        if let englishLayout {
            return String(
                localized:
                    "Choose Lynk Key from the Input menu, or press \(marker) to switch between Lynk Key and “\(englishLayout)”."
            )
        }
        return String(
            localized:
                "Choose Lynk Key from the Input menu, or press \(marker) to switch between Lynk Key and an English keyboard."
        )
    }

    var body: some View {
        switch reading {
        case .shortcut(let shortcut):
            // The artboard lays the text before the keys, the keys and the text after them
            // side by side, each moving to the next line whole when it does not fit.
            ShortcutSentence(
                sentence: Self.sentence(englishLayout: englishLayout), shortcut: shortcut,
                fontSize: 13, wrap: .pieces)
        case .none:
            Text(
                "Choose Lynk Key from the Input menu. macOS has no shortcut yet to switch quickly between Lynk Key and an English keyboard."
            )
            .font(.system(size: 13))
            .fixedSize(horizontal: false, vertical: true)
            SystemSettingsLinkButton(
                title: String(localized: "Set a Shortcut in \(ui.systemSettings)"))
        case .unknown:
            Text("Choose Lynk Key from the Input menu.")
                .font(.system(size: 13))
                .fixedSize(horizontal: false, vertical: true)
            SystemSettingsLinkButton(
                title: String(localized: "Set a Shortcut in \(ui.systemSettings)"))
        }
    }
}

/// A sentence with the input-source shortcut drawn as keycaps at `marker`, so a translation
/// puts the keys wherever its word order needs them. VoiceOver reads it as one sentence
/// (`spoken`).
struct ShortcutSentence: View {
    /// U+FFFC OBJECT REPLACEMENT CHARACTER: stands for the keycaps in the localized text.
    nonisolated static let marker = "\u{FFFC}"

    enum Wrap {
        /// Text before, keys, text after: three pieces side by side (artboard
        /// OnboardingEnableDone).
        case pieces
        /// Word by word, as running text (artboard OnboardingNotSelected).
        case words
    }

    let sentence: String
    let shortcut: InputSourceShortcut
    var fontSize: CGFloat
    var keycaps: Keycap.Size = .regular
    var wrap: Wrap

    /// The text around the marker, trimmed, and whether a space separated each side from
    /// the keys.
    struct Parts: Equatable {
        var before: String
        var after: String
        var spaceBefore: Bool
        var spaceAfter: Bool
    }

    /// nil when the localized sentence has no marker.
    nonisolated static func parts(of sentence: String) -> Parts? {
        let halves = sentence.components(separatedBy: marker)
        guard halves.count == 2 else { return nil }
        let before = halves[0]
        let after = halves[1]
        return Parts(
            before: before.trimmingCharacters(in: .whitespaces),
            after: after.trimmingCharacters(in: .whitespaces),
            spaceBefore: before.last?.isWhitespace ?? false,
            spaceAfter: after.first?.isWhitespace ?? false)
    }

    /// What VoiceOver reads: the sentence with the keys as text.
    nonisolated static func spoken(_ sentence: String, shortcut: InputSourceShortcut) -> String {
        sentence.replacingOccurrences(of: marker, with: shortcut.inlineText)
    }

    var body: some View {
        Group {
            if let parts = Self.parts(of: sentence) {
                switch wrap {
                case .pieces: piecesFlow(parts)
                case .words: wordsFlow(parts)
                }
            } else {
                Text(verbatim: Self.spoken(sentence, shortcut: shortcut))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.system(size: fontSize))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: Self.spoken(sentence, shortcut: shortcut)))
        .accessibilityAddTraits(.isStaticText)
    }

    private var caps: some View {
        ShortcutKeycaps(shortcut: shortcut, size: keycaps, inSentence: true)
    }

    // Artboard OnboardingEnableDone: 6 pt between the pieces and between the lines.
    private func piecesFlow(_ parts: Parts) -> some View {
        InlineFlow(spacing: 6, lineSpacing: 6) {
            if !parts.before.isEmpty { Text(verbatim: parts.before) }
            caps
            if !parts.after.isEmpty { Text(verbatim: parts.after) }
        }
    }

    // Artboard OnboardingNotSelected: a space between words, lines as tall as a keycap
    // plus 4 pt (22 pt apart with the small keycaps).
    private func wordsFlow(_ parts: Parts) -> some View {
        var before = Self.words(parts.before)
        var after = Self.words(parts.after)
        // Punctuation against the keys stays on their line.
        let leading = parts.spaceBefore ? nil : before.popLast()
        let trailing = parts.spaceAfter ? nil : (after.isEmpty ? nil : after.removeFirst())
        let space = (" " as NSString).size(withAttributes: [
            .font: NSFont.systemFont(ofSize: fontSize)
        ]).width
        return InlineFlow(spacing: space, lineSpacing: 4, minLineHeight: keycaps.height) {
            ForEach(Array(before.enumerated()), id: \.offset) { _, word in Text(verbatim: word) }
            HStack(spacing: 0) {
                if let leading { Text(verbatim: leading) }
                caps
                if let trailing { Text(verbatim: trailing) }
            }
            ForEach(Array(after.enumerated()), id: \.offset) { _, word in Text(verbatim: word) }
        }
    }

    nonisolated static func words(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map(String.init)
    }
}

/// Lays pieces out as running text: left to right; a piece that does not fit on the line
/// starts the next one, and a piece wider than a whole line wraps inside it (then the next
/// piece starts a new line), as CSS flex-wrap does in the artboards. The pieces of a line
/// are centered on it (keycaps are taller than the text).
struct InlineFlow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat
    var minLineHeight: CGFloat = 0

    private struct Line {
        var items: [(index: Int, size: CGSize)] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func lines(width maxWidth: CGFloat, _ subviews: Subviews) -> [Line] {
        var lines = [Line()]
        func add(_ index: Int, _ size: CGSize) {
            let gap = lines[lines.count - 1].items.isEmpty ? 0 : spacing
            lines[lines.count - 1].items.append((index, size))
            lines[lines.count - 1].width += gap + size.width
            lines[lines.count - 1].height = max(
                lines[lines.count - 1].height, size.height, minLineHeight)
        }
        for (index, subview) in subviews.enumerated() {
            let ideal = subview.sizeThatFits(.unspecified)
            let current = lines[lines.count - 1]
            let gap = current.items.isEmpty ? 0 : spacing
            if current.width + gap + ideal.width <= maxWidth {
                add(index, ideal)
                continue
            }
            if !current.items.isEmpty { lines.append(Line()) }
            if ideal.width <= maxWidth {
                add(index, ideal)
            } else {
                add(index, subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil)))
                lines.append(Line())
            }
        }
        return lines.filter { !$0.items.isEmpty }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = lines(width: proposal.width ?? .infinity, subviews)
        let height =
            lines.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(0, lines.count - 1))
        return CGSize(width: lines.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        var y = bounds.minY
        for line in lines(width: bounds.width, subviews) {
            var x = bounds.minX
            for (index, size) in line.items {
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (line.height - size.height) / 2),
                    anchor: .topLeading, proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += line.height + lineSpacing
        }
    }
}

/// The input source shortcut row of step 2: the real shortcut as keycaps (D2), never a
/// guessed one (N5; artboards OnboardingEnable, OnboardingEnableNotes).
struct ShortcutLine: View {
    let reading: InputSourceShortcut.Reading
    let englishLayout: String?
    private let ui = SystemUINames.system()

    var body: some View {
        switch reading {
        case .shortcut(let shortcut):
            HStack(spacing: 12) {
                ShortcutKeycaps(shortcut: shortcut)
                switchText
                    .font(.system(size: 13))
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .none:
            HStack(spacing: 12) {
                Text("There’s no shortcut yet to switch quickly to an English keyboard.")
                    .font(.system(size: 13))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                SystemSettingsLinkButton(title: String(localized: "Open \(ui.systemSettings)"))
            }
        case .unknown:
            HStack(spacing: 12) {
                Text("Couldn’t read the input source shortcut.")
                    .font(.system(size: 13))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                SystemSettingsLinkButton(title: String(localized: "Open \(ui.systemSettings)"))
            }
        }
    }

    private var switchText: Text {
        if let englishLayout {
            Text("The macOS shortcut to switch to “\(englishLayout)” for typing English")
        } else {
            Text("The macOS shortcut to switch to an English keyboard")
        }
    }
}

/// A small capsule button that opens the Keyboard pane of System Settings (N4).
struct SystemSettingsLinkButton: View {
    /// Already localized.
    let title: String

    var body: some View {
        Button(title) { SystemSettings.openKeyboard() }
            .controlSize(.small)
            .buttonBorderShape(.capsule)
            .fixedSize()
    }
}

/// Note under the cards that other Vietnamese input sources are on (D14), named as macOS
/// names them.
struct OtherSourcesNote: View {
    let names: [String]
    private let ui = SystemUINames.system()

    var body: some View {
        let list = names.map { "“\($0)”" }.formatted(.list(type: .and))
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "info.circle")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Hint(
                Text(
                    "Other Vietnamese input sources are on: \(list). You can remove some in \(ui.inputSourcesPath) to keep the list short."
                ))
        }
        .accessibilityElement(children: .combine)
    }
}

/// The input mode icon, from the geometry of `scripts/assets/MakeModeIcons.swift`. Fill it
/// even-odd so the V is a hole, as in the menu bar's template image.
struct InputModeBadge: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 22
        let sy = rect.height / 16
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            // The script draws with the origin at the bottom left.
            CGPoint(x: rect.minX + x * sx, y: rect.minY + (16 - y) * sy)
        }
        var path = Path(
            roundedRect: CGRect(
                x: rect.minX + 0.5 * sx, y: rect.minY + 0.5 * sy,
                width: 21 * sx, height: 15 * sy),
            cornerRadius: 4 * min(sx, sy), style: .circular)
        path.addLines([
            p(6.5, 12.25), p(8.3, 12.25), p(11.0, 5.875), p(13.7, 12.25),
            p(15.5, 12.25), p(11.9, 3.75), p(10.1, 3.75),
        ])
        path.closeSubpath()
        return path
    }
}

// MARK: Step 3

struct TypingStep: View {
    @Environment(OnboardingFlow.self) private var flow
    @Environment(SettingsModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow
    private let ui = SystemUINames.system()

    var body: some View {
        @Bindable var model = model
        @Bindable var flow = flow
        StepLayout(
            step: .typing, title: Text("Choose a Typing Method and Try It"),
            subtitle: Text("You can change this anytime in Lynk Key Settings.")
        ) {
            SegmentedPicker(
                String(localized: "Typing method"), selection: $model.settings.typingMethod,
                options: LynkKeySettings.TypingMethod.allCases.map { ($0, $0.title) }
            )
            .layoutProbe("onbSegmented-3")
            OnboardingCard(spacing: 10) {
                Text("Try typing")
                    .font(.system(size: 13, weight: .semibold))
                TextField(text: $flow.tryText, prompt: Text("Type here")) {
                    Text("Try typing")
                }
                .textFieldStyle(.roundedBorder)
                .controlSize(.large)
                .font(.system(size: 16))
                .accessibilityLabel(Text("Try typing"))
                .layoutProbe("onbTryField-3")
                Hint(Text("Try typing: \(SettingsSamples.tryIt(model.settings.typingMethod).keys)"))
                toneFixHint(SettingsSamples.toneFix(model.settings.typingMethod))
                if flow.status != .selected {
                    notActive
                }
            }
            .layoutProbe("onbCard-3")
        } buttons: {
            Button("Start Typing") {
                // First: closing the last window quits the app.
                openWindow(id: SettingsScene.id)
                dismiss()
                LynkSource.chooseIfOther()
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
        }
    }

    /// With ⌫ deleting the letter with its marks (D32), the remove and tone keys are the way
    /// to fix a wrong tone; VNI names a tone number rather than a tone key.
    private func toneFixHint(_ fix: ToneFix) -> some View {
        model.settings.typingMethod == .vni
            ? Hint(
                Text(
                    "Wrong tone mark? Type \(fix.removeKey) to remove it, or the right tone number to change it: \(fix.typed), then \(fix.changeKey), gives \(fix.changed.result).",
                    comment:
                        "Onboarding step 3, VNI. Placeholders: remove key 0, word typed (toan1), right tone number (2), result (toàn)."
                ))
            : Hint(
                Text(
                    "Wrong tone mark? Type \(fix.removeKey) to remove it, or the right tone key to change it: \(fix.typed), then \(fix.changeKey), gives \(fix.changed.result).",
                    comment:
                        "Onboarding step 3, Telex. Placeholders: remove key z, word typed (toans), right tone key (f), result (toàn)."
                ))
    }

    /// The hint while Lynk Key is not the current input source (N5; artboard OnboardingNotSelected).
    @ViewBuilder private var notActive: some View {
        if let shortcut = flow.shortcut.shortcut {
            ShortcutSentence(
                sentence: Self.notActiveSentence(lynkKeyInputSource: ui.lynkKeyInputSource),
                shortcut: shortcut, fontSize: 12, keycaps: .small, wrap: .words
            )
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        } else {
            Hint(
                Text(
                    "Lynk Key isn’t the current input source: choose “\(ui.lynkKeyInputSource)” from the Input menu, then try typing."
                ))
        }
    }

    /// The hint with `ShortcutSentence.marker` where the shortcut goes.
    static func notActiveSentence(lynkKeyInputSource: String) -> String {
        let marker = ShortcutSentence.marker
        return String(
            localized:
                "Lynk Key isn’t the current input source: choose “\(lynkKeyInputSource)” from the Input menu or press \(marker), then try typing."
        )
    }
}

extension OnboardingFlow {
    /// Turns Lynk Key on, then goes on by itself to the step where it is tried, with Lynk Key chosen.
    fileprivate func turnOnAndTry() async {
        await enable()
        guard step == .enable, status.isEnabled else { return }
        next()
        if !LynkSource.chooseIfOther() { LynkSource.reopenApp() }
    }
}
