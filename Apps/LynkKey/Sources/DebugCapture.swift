#if DEBUG
    import AppKit
    import ApplicationServices
    import SwiftUI

    /// The middle of the primary display (the one with the menu bar), where captures put a
    /// window. Not off-screen: macOS pulls such a window into a corner and AppKit saves that
    /// frame. Not `NSScreen.main`: the key window's screen may be 1x, and the pass values are
    /// made at 2x.
    @MainActor func centeredFrame(size: NSSize) -> NSRect {
        let visible =
            NSScreen.screens.first?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: size.width, height: size.height)
        return NSRect(
            x: (visible.midX - size.width / 2).rounded(),
            y: (visible.midY - size.height / 2).rounded(),
            width: size.width, height: size.height)
    }

    /// Puts a capture window in the middle of the primary display; the shot holds that window
    /// alone (`DebugCapture.compositedImage`).
    @MainActor func placeForCapture(_ window: NSWindow, size: NSSize) {
        window.setFrame(centeredFrame(size: size), display: false)
    }

    /// Debug only: the in-app captures that need fake services, run by
    /// scripts/selftest/settings-window on an ad hoc re-signed copy (docs/internal/UIChecks.md).
    /// Each `--capture-*` flag writes PNGs, light and dark, and a `frames.json` that Check.swift
    /// reads.
    @MainActor
    enum DebugCapture {
        /// The layout probes' frames while capturing; a view that disappears takes its frame out
        /// (`LayoutProbeModifier`).
        static var frames: [String: CGRect] = [:]

        /// The probe closure installed while capturing.
        static var probe: (@MainActor @Sendable (String, CGRect) -> Void)? {
            guard onboardingDirectory != nil || reportDirectory != nil || updatesDirectory != nil
            else { return nil }
            return { @MainActor name, frame in
                DebugCapture.frames[name] = frame.isNull ? nil : frame
            }
        }

        // MARK: Onboarding

        /// `--onboarding <1|2|3>`: open the onboarding window at that step (real services).
        static let onboardingStep: OnboardingFlow.Step? = {
            let args = CommandLine.arguments
            guard let i = args.firstIndex(of: "--onboarding"), i + 1 < args.count,
                let n = Int(args[i + 1])
            else { return nil }
            return OnboardingFlow.Step(rawValue: n)
        }()

        /// `--capture-onboarding <dir>`: every onboarding screen on fixed services
        /// (`onboarding-<shot>-<mode>.png`, shots listed in `startOnboarding`).
        static let onboardingDirectory: URL? = {
            let args = CommandLine.arguments
            guard let i = args.firstIndex(of: "--capture-onboarding"), i + 1 < args.count else {
                return nil
            }
            return URL(fileURLWithPath: args[i + 1], isDirectory: true)
        }()

        /// `--shortcut none|unknown`: pretend the input source shortcut reads so (captures, and
        /// the shortcut row of Typing).
        static let shortcutArgument: InputSourceShortcut.Reading? = {
            let args = CommandLine.arguments
            guard let i = args.firstIndex(of: "--shortcut"), i + 1 < args.count else { return nil }
            switch args[i + 1] {
            case "none": return InputSourceShortcut.Reading.none
            case "unknown": return InputSourceShortcut.Reading.unknown
            default: return nil
            }
        }()

        /// The shortcut the captures' flow reads; nil reads the real one.
        static var shortcutNow: InputSourceShortcut.Reading? = shortcutArgument

        static var onboardingFlow: OnboardingFlow?
        static var onboardingDetector: FakeInputMethodDetector?
        static var onboardingInstaller: FakeInputMethodInstaller?
        /// The Settings window's actions, for `--capture-uninstall`.
        static var actions: InputMethodActions?

        static func startOnboarding() {
            guard let directory = onboardingDirectory else { return }
            NSApp.setActivationPolicy(.accessory)
            try? FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true)
            Task { @MainActor in
                // The window opens once the Settings window has appeared (LaunchRouting).
                let window = await window("onboarding window") {
                    $0.title == String(localized: "Set Up Lynk Key")
                }
                guard let flow = onboardingFlow else {
                    print("no onboarding flow")
                    exit(1)
                }
                placeForCapture(window, size: window.frame.size)
                if CommandLine.arguments.contains("--active") {
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate()
                    window.makeKeyAndOrderFront(nil)
                }
                var report: [String: [String: [Double]]] = [:]
                // Probes report changes only: show another step so step 1's report again, and
                // drop the Settings window's probes.
                flow.show(.typing)
                require(
                    await poll { frames.keys.contains { $0.hasSuffix("-3") } }, "step 3's probes")
                frames = frames.filter { $0.key.hasPrefix("onb") }
                for (mode, name) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                    await applyAppearance(name, to: window)
                    let openKey = onboardingDetector?.found ?? []
                    onboardingInstaller?.current = .installed(version: nil)
                    onboardingInstaller?.enableWaits = false
                    onboardingInstaller?.failure = nil
                    onboardingInstaller?.genuine = true
                    shortcutNow = shortcutArgument
                    flow.start()
                    flow.tryText = ""
                    let installer = onboardingInstaller
                    let detector = onboardingDetector
                    let shots: [(String, @MainActor () async -> Void)] = [
                        // "Move Lynk Key to %@": not the owner copy, nothing installed (D37).
                        (
                            "0-move",
                            {
                                installer?.ownerCopy = false
                                installer?.current = .notInstalled
                                flow.refresh()
                            }
                        ),
                        // The fixed services: the owner copy, Lynk Key installed, not enabled.
                        (
                            "1",
                            {
                                installer?.ownerCopy = true
                                installer?.current = .installed(version: nil)
                                flow.refresh()
                                flow.show(.oldInputMethods)
                            }
                        ),
                        // As in the mockup: the user quit OpenKey, step 1 is done.
                        (
                            "2",
                            {
                                detector?.found = []
                                flow.refresh()
                                flow.show(.enable)
                            }
                        ),
                        // Unreadable shortcut, another Vietnamese source on (D14).
                        (
                            "2-notes",
                            {
                                shortcutNow = InputSourceShortcut.Reading.unknown
                                detector?.otherSources = ["Tiếng Việt – Telex"]
                                flow.refresh()
                            }
                        ),
                        // Waiting for the click on macOS's dialog.
                        (
                            "2-waiting",
                            {
                                shortcutNow = shortcutArgument
                                detector?.otherSources = []
                                flow.refresh()
                                installer?.enableWaits = true
                                Task { @MainActor in await flow.enable() }
                                require(await poll { flow.isWorking }, "Bật Lynk Key waiting")
                            }
                        ),
                        // The wait ends with Lynk Key still off.
                        (
                            "2-failed",
                            {
                                installer?.enableOutcome = .notEnabled
                                installer?.release = .notEnabled
                                while flow.isWorking {
                                    try? await Task.sleep(for: .milliseconds(20))
                                }
                            }
                        ),
                        // "Try Again" hits an install error.
                        (
                            "2-error",
                            {
                                installer?.enableWaits = false
                                installer?.failure = .invalidSignature
                                await flow.enable()
                            }
                        ),
                        // The capture skips "Reinstall"; this time the user allows.
                        (
                            "2-done",
                            {
                                installer?.failure = nil
                                installer?.enableOutcome = .enabled
                                await flow.enable()
                            }
                        ),
                        (
                            "2-done-noshortcut",
                            {
                                shortcutNow = InputSourceShortcut.Reading.none
                                flow.refresh()
                            }
                        ),
                        (
                            "3",
                            {
                                shortcutNow = shortcutArgument
                                flow.refresh()
                                flow.tryText = "Tôi yêu tiếng Việt"
                                flow.show(.typing)
                            }
                        ),
                    ]
                    for (key, setUp) in shots {
                        await setUp()
                        await captureSettled(
                            window,
                            to: directory.appendingPathComponent("onboarding-\(key)-\(mode).png"),
                            "onboarding \(key) \(mode)")
                        // Step views name their probes "<name>-<step>": keep the shown step's.
                        var entry: [String: [Double]] = [:]
                        for (name, r) in frames {
                            let parts = name.split(separator: "-", maxSplits: 1).map(String.init)
                            if parts.count == 2 {
                                // "<step>" or "<step>.<screen>" (step 2 swaps screens).
                                let current = "\(flow.step.rawValue)"
                                guard parts[1] == current || parts[1].hasPrefix(current + ".")
                                else { continue }
                                entry[parts[0]] = [
                                    Double(r.minX), Double(r.minY), Double(r.width),
                                    Double(r.height),
                                ]
                            } else {
                                entry[name] = [
                                    Double(r.minX), Double(r.minY), Double(r.width),
                                    Double(r.height),
                                ]
                            }
                        }
                        if let b = window.standardWindowButton(.closeButton), let s = b.superview {
                            let r = s.convert(b.frame, to: nil)
                            entry["close"] = [
                                Double(r.minX), Double(window.frame.height - r.maxY),
                                Double(r.width), Double(r.height),
                            ]
                        }
                        entry["window"] = [
                            0, 0, Double(window.frame.width), Double(window.frame.height),
                        ]
                        // Check (f): no title text (`.hiddenTitleBar`, LynkKeyApp).
                        entry["titleHidden"] = [window.titleVisibility == .hidden ? 1 : 0]
                        report["onboarding-\(key)-\(mode)"] = entry
                        if mode == "light" {
                            try? await accessibilityTree(window).write(
                                to: directory.appendingPathComponent(
                                    "onboarding-\(key)-accessibility.txt"),
                                atomically: true, encoding: .utf8)
                        }
                    }
                    onboardingDetector?.found = openKey
                }
                if let data = try? JSONSerialization.data(
                    withJSONObject: report, options: [.sortedKeys, .prettyPrinted])
                {
                    try? data.write(to: directory.appendingPathComponent("frames.json"))
                }
                print("captured to \(directory.path)")
                exit(0)
            }
        }

        // MARK: Uninstall alert

        /// `--capture-uninstall <dir>`: the uninstall alerts and the "Remove Lynk Key from Your Input
        /// Sources" sheet, laid out without running anything (`uninstall-<shot>-<mode>.png`).
        static let uninstallDirectory: URL? = {
            let args = CommandLine.arguments
            guard let i = args.firstIndex(of: "--capture-uninstall"), i + 1 < args.count else {
                return nil
            }
            return URL(fileURLWithPath: args[i + 1], isDirectory: true)
        }()

        static func startUninstall() {
            guard let directory = uninstallDirectory else { return }
            NSApp.setActivationPolicy(.accessory)
            try? FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true)
            Task { @MainActor in
                let window = await window("Settings window") { _ in true }
                placeForCapture(window, size: SettingsScene.defaultSize)
                var report: [String: [String: [Double]]] = [:]
                for (mode, name) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                    await applyAppearance(name, to: window)
                    let sample = UninstallReport(
                        movedToTrash: true, stillEnabled: false, dataDeleted: true)
                    let alerts: [(String, NSAlert)] = [
                        ("confirm", UninstallAlert.confirmation().0),
                        ("done", UninstallAlert.done(sample, appMovedToTrash: true)),
                        ("done-left-behind", UninstallAlert.done(sample, appMovedToTrash: false)),
                    ]
                    for (key, alert) in alerts {
                        // The window `runModal` would show, without the modal loop.
                        alert.layout()
                        let panel = alert.window
                        panel.appearance = NSAppearance(named: name)
                        panel.orderFront(nil)
                        placeForCapture(panel, size: panel.frame.size)
                        // The shot holds the alert alone, so its glass gets the window background
                        // behind it, roughly what it covers over the Settings window.
                        await captureSettled(
                            panel,
                            to: directory.appendingPathComponent("uninstall-\(key)-\(mode).png"),
                            background: .windowBackgroundColor, "alert \(key) \(mode)")
                        report["uninstall-\(key)-\(mode)"] = [
                            "sheet": [0, 0, Double(panel.frame.width), Double(panel.frame.height)]
                        ]
                        panel.orderOut(nil)
                        require(await poll { !panel.isVisible }, "alert \(key) to close")
                    }
                    window.makeKeyAndOrderFront(nil)
                    let sheets: [(String, Bool)] = [("remove", false), ("remove-hint", true)]
                    for (key, lynkKeyIsSelected) in sheets {
                        actions?.showUninstallSheetForCapture(
                            true, lynkKeyIsSelected: lynkKeyIsSelected)
                        require(await poll { window.attachedSheet != nil }, "sheet \(key)")
                        guard let sheet = window.attachedSheet else {
                            print("no sheet for \(key)")
                            exit(1)
                        }
                        await captureSettled(
                            sheet,
                            to: directory.appendingPathComponent("uninstall-\(key)-\(mode).png"),
                            background: .windowBackgroundColor, "sheet \(key) \(mode)")
                        report["uninstall-\(key)-\(mode)"] = [
                            "sheet": [0, 0, Double(sheet.frame.width), Double(sheet.frame.height)]
                        ]
                        actions?.showUninstallSheetForCapture(false)
                        require(await poll { window.attachedSheet == nil }, "sheet \(key) to close")
                    }
                }
                if let data = try? JSONSerialization.data(
                    withJSONObject: report, options: [.sortedKeys, .prettyPrinted])
                {
                    try? data.write(to: directory.appendingPathComponent("frames.json"))
                }
                print("captured to \(directory.path)")
                exit(0)
            }
        }

        // MARK: Problem report window

        /// `--capture-report <dir>`: the "Report a Typing Problem" window filled with the
        /// artboard's sample (`fillReportSample`), never the user's apps, log or crash reports,
        /// in each of `reportStates` (`report-<state>-<mode>.png`). Nothing is opened or sent.
        static let reportDirectory: URL? = {
            let args = CommandLine.arguments
            guard let i = args.firstIndex(of: "--capture-report"), i + 1 < args.count else {
                return nil
            }
            return URL(fileURLWithPath: args[i + 1], isDirectory: true)
        }()

        /// The `state` values of the artboard ReportWindow that the capture shows; "discard" is
        /// the alert alone.
        static let reportStates = [
            "default", "loading", "timeout", "empty", "unreadable", "long", "toolong", "discard",
            "opened",
        ]

        /// The artboard's sample: Google Chrome 143.0 on messenger.com, three examples, three
        /// merged log lines and one crash.
        static func fillReportSample(_ draft: ReportDraft) {
            let app = ReportedApp(
                bundleID: "com.google.Chrome", name: "Google Chrome", version: "143.0")
            draft.setChoices([app])
            draft.state.fields = ReportFields(
                appID: app.bundleID, website: "messenger.com",
                keys: "Xin chaof, tieengs Vieetj", got: "Xin chào, tiếng Vit",
                expected: "Xin chào, tiếng Việt")
            draft.diagnostics = reportDiagnosticsSample
        }

        /// The artboard's log: 28, 3 and 2 repeats on 11/12, 10/12 and 09/12 of this year, and a
        /// crash on 10/12.
        static let reportDiagnosticsSample: ReportDiagnostics = {
            let calendar = Calendar.current
            let year = calendar.component(.year, from: Date())
            func date(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
                calendar.date(
                    from: DateComponents(
                        year: year, month: 12, day: day, hour: hour, minute: minute)) ?? Date()
            }
            let prefix = "com.waynedevvn.lynkkey"
            let inputMethod = prefix + ".inputmethod.LynkKey"
            func repeated(_ count: Int, _ newest: Date, _ subsystem: String, _ message: String)
                -> [FaultLogEntry]
            {
                (0..<count).map { i in
                    FaultLogEntry(
                        date: newest.addingTimeInterval(-Double(i) * 60), level: .error,
                        subsystem: subsystem,
                        category: "app", message: message)
                }
            }
            var sample = ReportDiagnostics()
            sample.subsystemPrefix = prefix
            sample.faults =
                repeated(28, date(11, 14, 40), prefix, "event=enable-failed kind=invalidSignature")
                + repeated(3, date(10, 14, 2), inputMethod, "event=off-main site=menu")
                + repeated(2, date(9, 9, 15), prefix, "event=install-copy-failed code=513")
            sample.crashes = [
                InputMethodCrash(
                    date: date(10, 14, 2), exceptionType: "EXC_CRASH", signal: "SIGSEGV")
            ]
            return sample
        }()

        /// Puts the open draft in `state` (`reportStates`).
        private static func showReportState(_ state: String, _ controller: ReportWindowController) {
            let draft = controller.draft
            draft.state = ReportDraftState()
            fillReportSample(draft)
            draft.maxURLLength = ProblemReport.maxURLLength
            var diagnostics = reportDiagnosticsSample
            switch state {
            case "loading":
                draft.diagnostics = nil
            case "timeout", "unreadable":
                diagnostics.faults = []
                diagnostics.logState = state == "timeout" ? .timedOut : .unreadable
                draft.diagnostics = diagnostics
            case "empty":
                diagnostics.faults = []
                diagnostics.crashes = []
                draft.diagnostics = diagnostics
            // The sample is short: limits set from its own URLs give the states a long report gets.
            case "long":
                draft.maxURLLength =
                    controller.report.issueURL(includingLog: false).absoluteString.count
            case "toolong":
                draft.maxURLLength = 0
            case "opened":
                draft.state.markOpenedOnGitHub()
            default:
                break
            }
        }

        static func startReport() {
            guard let directory = reportDirectory else { return }
            NSApp.setActivationPolicy(.accessory)
            try? FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true)
            Task { @MainActor in
                // The window opens with the Updates & Support page (`UpdatesSupportView`).
                require(
                    await poll(timeout: .seconds(10)) { ReportWindowController.current != nil },
                    "report window")
                guard let controller = ReportWindowController.current,
                    let window = controller.window
                else { exit(1) }
                placeForCapture(window, size: window.frame.size)
                var report: [String: [String: [Double]]] = [:]
                for (mode, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                    await applyAppearance(appearance, to: window)
                    window.makeKeyAndOrderFront(nil)
                    for state in reportStates {
                        showReportState(state, controller)
                        let key = "report-\(state)-\(mode)"
                        let file = directory.appendingPathComponent("\(key).png")
                        if state == "discard" {
                            require(!controller.windowShouldClose(window), "the discard question")
                            require(await poll { window.attachedSheet != nil }, "the discard alert")
                            guard let sheet = window.attachedSheet else { exit(1) }
                            await captureSettled(
                                sheet, to: file, background: .windowBackgroundColor, "\(key)")
                            report[key] = [
                                "sheet": [
                                    0, 0, Double(sheet.frame.width), Double(sheet.frame.height),
                                ]
                            ]
                            window.endSheet(sheet, returnCode: .alertFirstButtonReturn)
                            require(
                                await poll { window.attachedSheet == nil },
                                "the discard alert to close")
                            continue
                        }
                        await captureSettled(window, to: file, key)
                        // Window points from the top-left, title bar included, as the probes
                        // report; "content" is the size of the area under the title bar.
                        var shot: [String: [Double]] = [
                            "window": [
                                0, 0, Double(window.frame.width), Double(window.frame.height),
                            ],
                            "content": [
                                0, 0, Double(window.contentLayoutRect.width),
                                Double(window.contentLayoutRect.height),
                            ],
                        ]
                        for (name, frame) in frames
                        where name == "reportButtonBar" || name.hasPrefix("reportStatus-") {
                            shot[name] = [frame.minX, frame.minY, frame.width, frame.height].map(
                                Double.init)
                        }
                        report[key] = shot
                    }
                }
                if let data = try? JSONSerialization.data(
                    withJSONObject: report, options: [.sortedKeys, .prettyPrinted])
                {
                    try? data.write(to: directory.appendingPathComponent("frames.json"))
                }
                print("captured to \(directory.path)")
                exit(0)
            }
        }

        // MARK: Updates page of an official build

        /// `--capture-updates <dir>`: "Updates & Support" as an official build shows it, at each of
        /// `updatesStages`, on fake updater and channel store, so Sparkle never runs and no
        /// setting is written (`updates-release-<stage>-<mode>.png`). The app is not activated,
        /// so as not to take focus from the user, and selected segments are grey. Frames come
        /// from the layout probes: the ad hoc re-signed copy has no Accessibility permission.
        static let updatesDirectory: URL? = {
            let args = CommandLine.arguments
            guard let i = args.firstIndex(of: "--capture-updates"), i + 1 < args.count else {
                return nil
            }
            return URL(fileURLWithPath: args[i + 1], isDirectory: true)
        }()

        /// The artboard's release version line (D25); nil outside `--capture-updates`.
        nonisolated static let releaseVersionSample: String? =
            CommandLine.arguments.contains("--capture-updates")
            ? AppVersion.nameAndVersion(
                marketing: "0.1.0", build: "6520", commit: nil, debug: false, official: true)
            : nil

        /// The SettingsAbout artboard's `stage` values, as appcast item channels (`ReleaseChannel`).
        static let updatesStages: [(key: String, itemChannels: [String?])] = [
            ("nostable", ["beta", "beta"]),
            ("stable", ["beta", nil, "beta"]),
        ]

        /// The probes `--capture-updates` records; "installedBuild" must be absent on a release
        /// build.
        static let updatesProbes = [
            "firstRow", "autoCheck", "releaseChannel", "channelControl", "installedBuild",
        ]

        /// The official build's update model for `--capture-updates`; nil otherwise.
        static let updatesModel: UpdatesModel? = {
            guard updatesDirectory != nil else { return nil }
            return UpdatesModel(
                backend: CaptureUpdater(), channels: ReleaseChannels(store: CaptureChannelStore()))
        }()

        static func startUpdates() {
            guard let directory = updatesDirectory, let updates = updatesModel else { return }
            NSApp.setActivationPolicy(.accessory)
            try? FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true)
            Task { @MainActor in
                let window = await window("Settings window") { $0.sheetParent == nil }
                placeForCapture(window, size: SettingsScene.defaultSize)
                var report: [String: [String: [Double]]] = [:]
                for (mode, name) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                    await applyAppearance(name, to: window)
                    window.makeKeyAndOrderFront(nil)
                    for stage in updatesStages {
                        // The first load decides Beta; a later stable item leaves the user there (D7).
                        updates.channels.appcastLoaded(itemChannels: stage.itemChannels)
                        let stableOn = stage.itemChannels.contains { $0 == nil }
                        require(
                            await poll {
                                segmentedControls(in: window.contentView).first {
                                    $0.accessibilityLabel() == String(localized: "Release channel")
                                        && $0.segmentCount == 2
                                }.map { $0.isEnabled(forSegment: 1) == stableOn } ?? false
                            }, "the channel row of stage \(stage.key)")
                        let key = "updates-release-\(stage.key)-\(mode)"
                        await captureSettled(
                            window, to: directory.appendingPathComponent("\(key).png"), key)
                        // Window points from the top-left.
                        var shot: [String: [Double]] = [:]
                        for name in updatesProbes {
                            if let r = frames[name] {
                                shot[name] = [r.minX, r.minY, r.width, r.height].map(Double.init)
                            }
                        }
                        shot["window"] = [
                            0, 0, Double(window.frame.width), Double(window.frame.height),
                        ]
                        shot["versionSample"] = [
                            AppVersion.nameAndVersion == releaseVersionSample ? 1 : 0
                        ]
                        if let control = segmentedControls(in: window.contentView).first(where: {
                            $0.accessibilityLabel() == String(localized: "Release channel")
                        }) {
                            shot["channelEnabled"] = (0..<control.segmentCount).map {
                                control.isEnabled(forSegment: $0) ? 1 : 0
                            }
                            shot["channelSelected"] = [Double(control.selectedSegment)]
                        }
                        report[key] = shot
                    }
                }
                if let data = try? JSONSerialization.data(
                    withJSONObject: report, options: [.sortedKeys, .prettyPrinted])
                {
                    try? data.write(to: directory.appendingPathComponent("frames.json"))
                }
                print("captured to \(directory.path)")
                exit(0)
            }
        }

        private static func segmentedControls(in view: NSView?) -> [NSSegmentedControl] {
            guard let view else { return [] }
            return view.subviews.flatMap {
                ($0 as? NSSegmentedControl).map { [$0] } ?? segmentedControls(in: $0)
            }
        }

        /// The window's accessibility tree as VoiceOver gets it, one element per line. Read through
        /// the AX API, because SwiftUI builds its tree only for an AX client, from a background
        /// thread while the main thread answers. Needs the launching app's Accessibility
        /// permission.
        static func accessibilityTree(_ window: NSWindow) async -> String {
            let pid = ProcessInfo.processInfo.processIdentifier
            let title = window.title
            return await withCheckedContinuation { continuation in
                Thread.detachNewThread {
                    continuation.resume(returning: axDump(pid: pid, windowTitle: title))
                }
            }
        }

        nonisolated private static func axDump(pid: pid_t, windowTitle: String) -> String {
            func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
                var value: CFTypeRef?
                return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success
                    ? value : nil
            }
            func string(_ element: AXUIElement, _ name: String) -> String? {
                guard let value = attribute(element, name) else { return nil }
                if CFGetTypeID(value) == CFStringGetTypeID() { return value as? String }
                if CFGetTypeID(value) == CFNumberGetTypeID()
                    || CFGetTypeID(value) == CFBooleanGetTypeID()
                {
                    return "\(value)"
                }
                return nil
            }
            var lines: [String] = []
            func walk(_ element: AXUIElement, depth: Int) {
                guard depth < 40 else { return }
                var parts = [string(element, kAXRoleAttribute) ?? "?"]
                for (key, name) in [
                    ("title", kAXTitleAttribute), ("desc", kAXDescriptionAttribute),
                    ("value", kAXValueAttribute), ("help", kAXHelpAttribute),
                ] {
                    if let v = string(element, name), !v.isEmpty { parts.append("\(key)=\"\(v)\"") }
                }
                if string(element, kAXEnabledAttribute) == "0" { parts.append("disabled") }
                lines.append(String(repeating: "  ", count: depth) + parts.joined(separator: " "))
                for child in (attribute(element, kAXChildrenAttribute) as? [AXUIElement]) ?? [] {
                    walk(child, depth: depth + 1)
                }
            }
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 5)
            let windows = (attribute(app, kAXWindowsAttribute) as? [AXUIElement]) ?? []
            guard
                let window = windows.first(where: { string($0, kAXTitleAttribute) == windowTitle })
                    ?? windows.first
            else {
                return "no AX window (trusted: \(AXIsProcessTrusted()))\n"
            }
            walk(window, depth: 0)
            return lines.joined(separator: "\n") + "\n"
        }

        /// `--settings-window`: open the Settings window at launch and leave the installed input
        /// method alone.
        static let settingsWindowOnly = CommandLine.arguments.contains("--settings-window")

        /// `--tampered`: show the "Reinstall" banner (`InputMethodActions.forceTampered`) and leave
        /// the installed input method alone.
        static let tampered = CommandLine.arguments.contains("--tampered")

        /// `--appearance light|dark`: this app alone draws in that appearance (N4).
        /// `-AppleInterfaceStyle` as an argument does not change the windows' appearance
        /// (macOS 27.2).
        static func applyAppearanceOverride() {
            let args = CommandLine.arguments
            guard let i = args.firstIndex(of: "--appearance"), i + 1 < args.count else { return }
            switch args[i + 1] {
            case "light": NSApp.appearance = NSAppearance(named: .aqua)
            case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
            default: break
            }
        }

        // MARK: Waiting for a state, not a clock

        /// The polling step, one frame at 60 Hz: a `Task.sleep`, so the run loop turns and
        /// SwiftUI applies its updates between reads.
        static let frameStep = Duration.milliseconds(16)

        /// Polls `condition` once per frame until it holds; false after `timeout`.
        static func poll(timeout: Duration = .seconds(3), _ condition: () -> Bool) async -> Bool {
            let clock = ContinuousClock()
            let deadline = clock.now + timeout
            while !condition() {
                if clock.now >= deadline { return condition() }
                try? await Task.sleep(for: frameStep)
            }
            return true
        }

        /// Waits until `read` gives the same value on `reads` reads one frame apart; false after
        /// `timeout`.
        static func settled<T: Equatable>(
            reads: Int = 3, timeout: Duration = .seconds(3), _ read: () -> T
        ) async -> Bool {
            let clock = ContinuousClock()
            let deadline = clock.now + timeout
            try? await Task.sleep(for: frameStep)
            var last = read()
            var same = 1
            while same < reads {
                if clock.now >= deadline { return false }
                try? await Task.sleep(for: frameStep)
                let now = read()
                same = now == last ? same + 1 : 1
                last = now
            }
            return true
        }

        /// Ends the capture run, naming `what`, when a state the next step needs did not come.
        static func require(_ ok: Bool, _ what: String) {
            guard !ok else { return }
            print("capture: timed out waiting for \(what)")
            exit(1)
        }

        /// The first visible window `matching`, waiting while the app launches; ends the run
        /// otherwise.
        static func window(_ what: String, matching: (NSWindow) -> Bool) async -> NSWindow {
            var found: NSWindow?
            _ = await poll(timeout: .seconds(10)) {
                found = NSApp.windows.first {
                    $0.isVisible && $0.contentView != nil && matching($0)
                }
                return found != nil
            }
            guard let found else {
                print(
                    "no \(what):",
                    NSApp.windows.map { "\($0.title) \($0.frame) visible=\($0.isVisible)" })
                exit(1)
            }
            return found
        }

        /// Sets the app's appearance and waits until `window` draws in it.
        static func applyAppearance(_ name: NSAppearance.Name, to window: NSWindow) async {
            NSApp.appearance = NSAppearance(named: name)
            require(
                await poll {
                    window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == name
                },
                "the \(name.rawValue) appearance")
        }

        /// What a shot of `window` depends on that the app can read; equal on consecutive frames
        /// means laid out.
        static func layoutState(_ window: NSWindow) -> String {
            let probes = frames.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(
                separator: ";")
            return
                "\(window.frame) \(window.isVisible) \(window.attachedSheet.map { "\($0.frame)" } ?? "-") \(probes)"
        }

        /// Writes a PNG of `window` once its layout state is stable, its drawing is flushed and two
        /// composited images in a row agree (`nearlyEqual`), so a sheet sliding in has ended; a
        /// spinner changes fewer pixels than that. Ends the run on timeout, naming `what`.
        static func captureSettled(
            _ window: NSWindow, to url: URL, background: NSColor? = nil, _ what: String
        ) async {
            let layoutOwner = window.sheetParent ?? window
            require(await settled { layoutState(layoutOwner) }, "\(what): layout")
            window.contentView?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            CATransaction.flush()
            var image: CGImage?
            if compositedImage(window) != nil {
                var previous: CGImage?
                let rested = await poll {
                    let now = compositedImage(window)
                    defer { previous = now }
                    guard let now, let previous else { return false }
                    if nearlyEqual(now, previous) {
                        image = now
                        return true
                    }
                    return false
                }
                require(rested, "\(what): drawing to come to rest")
            }
            capture(window, image: image, to: url, background: background)
        }

        /// Fewer than 0.5% of the pixels on a 4-pixel grid differ (any channel by more than 2).
        private static func nearlyEqual(_ a: CGImage, _ b: CGImage) -> Bool {
            guard a.width == b.width, a.height == b.height, a.bitsPerPixel == 32,
                b.bitsPerPixel == 32,
                a.bytesPerRow == b.bytesPerRow,
                let da = a.dataProvider?.data, let db = b.dataProvider?.data,
                let pa = CFDataGetBytePtr(da), let pb = CFDataGetBytePtr(db)
            else { return false }
            var differ = 0
            var total = 0
            for y in stride(from: 0, to: a.height, by: 4) {
                let row = y * a.bytesPerRow
                for x in stride(from: 0, to: a.width, by: 4) {
                    let i = row + x * 4
                    total += 1
                    if abs(Int(pa[i]) - Int(pb[i])) > 2 || abs(Int(pa[i + 1]) - Int(pb[i + 1])) > 2
                        || abs(Int(pa[i + 2]) - Int(pb[i + 2])) > 2
                        || abs(Int(pa[i + 3]) - Int(pb[i + 3])) > 2
                    {
                        differ += 1
                    }
                }
            }
            return total > 0 && differ * 200 < total
        }

        /// The window as the window server composites it, through `CGWindowListCreateImage`, which
        /// needs no permission for the app's own windows. The macOS 15+ SDK hides it from Swift,
        /// so it is looked up at run time; nil if it is gone.
        private static func compositedImage(_ window: NSWindow) -> CGImage? {
            typealias Create =
                @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
            guard let handle = dlopen(nil, RTLD_NOW),
                let sym = dlsym(handle, "CGWindowListCreateImage")
            else { return nil }
            let create = unsafeBitCast(sym, to: Create.self)
            // kCGWindowListOptionIncludingWindow = 8; kCGWindowImageBoundsIgnoreFraming = 1,
            // kCGWindowImageBestResolution = 8.
            return create(.null, 8, UInt32(window.windowNumber), 1 | 8)?.takeRetainedValue()
        }

        /// Writes `image`, else what `window` composites now, else its own drawing, as a PNG.
        private static func capture(
            _ window: NSWindow, image settledImage: CGImage? = nil, to url: URL,
            background: NSColor? = nil
        ) {
            var image = settledImage ?? compositedImage(window)
            if image == nil, let frameView = window.contentView?.superview {
                frameView.display()
                if let rep = frameView.bitmapImageRepForCachingDisplay(in: frameView.bounds) {
                    frameView.cacheDisplay(in: frameView.bounds, to: rep)
                    image = rep.cgImage
                }
            }
            guard var image else { return }
            if let background,
                let flat = flatten(image, on: background, appearance: window.effectiveAppearance)
            {
                image = flat
            }
            try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
                .write(to: url)
        }

        /// `image` drawn over `color` (resolved in `appearance`).
        private static func flatten(_ image: CGImage, on color: NSColor, appearance: NSAppearance)
            -> CGImage?
        {
            guard
                let context = CGContext(
                    data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                    bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return nil }
            var fill: CGColor?
            appearance.performAsCurrentDrawingAppearance { fill = color.cgColor }
            let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
            context.setFillColor(fill ?? .white)
            context.fill(rect)
            context.draw(image, in: rect)
            return context.makeImage()
        }
    }

    /// The updater of `--capture-updates`: checked today at 9:41 (the artboard's time).
    @MainActor
    final class CaptureUpdater: UpdaterBackend {
        var canCheckForUpdates = true
        var lastUpdateCheckDate: Date? = Calendar.current.date(
            bySettingHour: 9, minute: 41, second: 0, of: Date())
        var automaticallyChecksForUpdates = true
        func checkForUpdates() {}
        func observeChanges(_ changed: @escaping @MainActor @Sendable () -> Void) {}
        func allowedChannelsChanged() {}
    }

    /// The in-memory channel store of `--capture-updates`.
    @MainActor
    final class CaptureChannelStore: ReleaseChannelStore {
        var channel: ReleaseChannel?
        var stableReleaseExists: Bool?
    }
#endif
