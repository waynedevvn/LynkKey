import AppKit
import LynkKeyShared
import SwiftUI

/// Host app: the Settings window, the onboarding window and, on the official build only,
/// Sparkle's updater (D7). The entry point is main.swift.
///
/// The Settings window is the main window, so opening Lynk Key from Finder shows it; at launch
/// the onboarding window may open instead (`LaunchRouter`).
struct LynkKeyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = SettingsModel.appGroup()
    @State private var inputSource = InputSourceStatus()
    @State private var onboarding: OnboardingFlow
    @State private var actions: InputMethodActions
    /// Nil on every build but the official one (`SparkleUpdater`).
    @State private var updates: UpdatesModel?
    private let opensOnboarding: Bool

    init() {
        // "Report a Problem…" fills in the app used right before Lynk Key (`ReportDraft`).
        PreviousAppTracker.shared.start()
        #if DEBUG
            _updates = State(
                initialValue: DebugCapture.updatesModel ?? SparkleUpdater.startIfConfigured())
        #else
            _updates = State(initialValue: SparkleUpdater.startIfConfigured())
        #endif
        let installer = SystemInputMethodInstaller.standard()
        let (flow, opens) = LynkKeyApp.makeOnboarding(installer)
        _onboarding = State(initialValue: flow)
        let actions = InputMethodActions(installer: installer)
        _actions = State(initialValue: actions)
        #if DEBUG
            DebugCapture.actions = actions
        #endif
        opensOnboarding = opens
        LynkKeyApp.reconcileAtLaunch(actions)
        LynkKeyApp.checkInstalled(actions)
    }

    @MainActor
    private static func checkInstalled(_ actions: InputMethodActions) {
        #if DEBUG
            if DebugCapture.tampered {
                actions.forceTampered()
                return
            }
            // Captures run a re-signed copy: its team does not match the installed one.
            if DebugCapture.onboardingDirectory != nil || DebugCapture.uninstallDirectory != nil
                || DebugCapture.reportDirectory != nil || DebugCapture.updatesDirectory != nil
            {
                return
            }
        #endif
        // After the launch: the check validates the whole installed bundle.
        Task { @MainActor in actions.checkInstalled() }
    }

    /// D37: at launch the user is in Lynk Key, not typing elsewhere (D7), so the installed input
    /// method can be replaced (`InputMethodActions.startLaunchReconcile`).
    @MainActor
    private static func reconcileAtLaunch(_ actions: InputMethodActions) {
        #if DEBUG
            // Window captures and debug commands never touch the installed input method.
            if DebugCapture.onboardingDirectory != nil || DebugCapture.uninstallDirectory != nil
                || DebugCapture.reportDirectory != nil || DebugCapture.updatesDirectory != nil
                || DebugCapture.settingsWindowOnly || DebugCapture.tampered
            {
                return
            }
        #endif
        actions.startLaunchReconcile()
        if actions.installer.isOwnerCopy { ServicesMenu.register() }
    }

    /// The first tab, or the last for the captures that need it.
    private static var initialTab: MainWindow.Tab {
        #if DEBUG
            if DebugCapture.reportDirectory != nil || DebugCapture.updatesDirectory != nil {
                return .advanced
            }
        #endif
        return .home
    }

    /// The onboarding flow on the real services, and whether it opens at launch.
    @MainActor
    private static func makeOnboarding(_ installer: InputMethodInstaller) -> (OnboardingFlow, Bool)
    {
        var flow = OnboardingFlow(detector: WorkspaceInputMethodDetector(), installer: installer)
        var opens = LaunchRouter.opensOnboarding(installer.status())
        #if DEBUG
            if DebugCapture.uninstallDirectory != nil || DebugCapture.reportDirectory != nil
                || DebugCapture.updatesDirectory != nil
                || DebugCapture.settingsWindowOnly
            {
                opens = false
            }
            if let step = DebugCapture.onboardingStep {
                flow.forcedStartStep = step
                opens = true
            }
            if DebugCapture.onboardingDirectory != nil {
                // Fixed services, so every step has content.
                let detector = FakeInputMethodDetector([
                    FakeInputMethodDetector.running("OpenKey", bundleID: "com.tuyenmai.openkey")
                ])
                let fake = FakeInputMethodInstaller(.installed(version: nil))
                DebugCapture.onboardingDetector = detector
                DebugCapture.onboardingInstaller = fake
                flow = OnboardingFlow(
                    detector: detector,
                    installer: fake,
                    shortcut: { DebugCapture.shortcutNow ?? InputSourceShortcut.read() },
                    openKeyboardSettings: {})
                opens = true
            }
            DebugCapture.onboardingFlow = flow
        #endif
        return (flow, opens)
    }

    var body: some Scene {
        Window(Text("Lynk Key Settings"), id: SettingsScene.id) {
            MainWindow(tab: LynkKeyApp.initialTab)
                .modifier(FollowsTypeface())
                .environment(model)
                .environment(inputSource)
                .environment(\.inputMethodActions, actions)
                .environment(\.updates, updates)
                #if DEBUG
                    .environment(\.layoutProbe, DebugCapture.probe)
                #endif
                .modifier(LaunchRouting(opens: opensOnboarding))
                .onAppear {
                    guard !opensOnboarding else { return }
                    LynkSource.chooseIfOther()
                    ServiceHelper.offerAnywhere(ifWantedIn: model.settings)
                }
                // Any process of the user can replace the installed input method.
                .onReceive(
                    NotificationCenter.default.publisher(
                        for: NSApplication.didBecomeActiveNotification)
                ) { _ in
                    LynkKeyApp.checkInstalled(actions)
                }
        }
        // The title would take the room of the tabs; it stays set for VoiceOver.
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified)
        .defaultSize(SettingsScene.defaultSize)
        // The content's min and max frame bound the window (`MainWindow`).
        .windowResizability(.contentSize)
        .commands {
            AppCommands(model: model, updates: updates)
            TextEditingCommands()
        }

        Window(Text("Set Up Lynk Key"), id: OnboardingScene.id) {
            OnboardingWindow()
                .modifier(FollowsTypeface())
                .environment(onboarding)
                .environment(model)
                .environment(\.inputMethodActions, actions)
                #if DEBUG
                    .environment(\.layoutProbe, DebugCapture.probe)
                #endif
        }
        // The mockup has no title text; the title stays set for VoiceOver.
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        // Drops its Window menu item. On the Settings scene this would drop the standard menus too.
        .commandsRemoved()
    }
}

/// Swaps the Settings window, which SwiftUI opens first, for the onboarding window once per
/// launch when `opens` is true.
struct LaunchRouting: ViewModifier {
    let opens: Bool
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @MainActor private static var routed = false

    func body(content: Content) -> some View {
        content.onAppear {
            guard !Self.routed else { return }
            Self.routed = true
            guard opens else { return }
            openWindow(id: OnboardingScene.id)
            dismissWindow(id: SettingsScene.id)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
            DebugCapture.applyAppearanceOverride()
            DebugCapture.startOnboarding()
            DebugCapture.startUninstall()
            DebugCapture.startReport()
            DebugCapture.startUpdates()
        #endif
        // An input method that was killed could not do it; one that starts again hides it again.
        if let id = InputSourceStatus.inputMethodBundleID,
            NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty
        {
            SharedData.giveBackInputMenu()
        }
    }

    /// Closing the last window (Settings, onboarding or the problem report) quits, like
    /// System Settings.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
