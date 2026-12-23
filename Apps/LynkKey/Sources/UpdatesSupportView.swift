import AppKit
import SwiftUI

/// "Updates & Support" (artboards "SettingsAbout", "SettingsAboutDev"): the version card with
/// the update rows on the official build (D7) or the installed input method's build on a
/// development build (D25), then "Support".
struct UpdatesSupportView: View {
    @Environment(\.inputMethodActions) private var actions
    @Environment(\.updates) private var updates
    /// Development builds only, and not in `--capture-updates`.
    private static var showsInstalledInputMethod: Bool {
        #if DEBUG
            if DebugCapture.releaseVersionSample != nil { return false }
        #endif
        return AppVersion.isDevelopmentBuild
    }
    /// The installed input method's build, read off the main thread after each
    /// `InputMethodActions.installedChecks`; nothing shows before the first read (N5).
    @State private var installed: InstalledRead = .unread
    enum InstalledRead: Equatable {
        case unread, notInstalled
        case build(String)
    }
    @Environment(SettingsModel.self) private var model

    /// Text goes to the AI tool without being asked (D46).
    private var sendsWhileWriting: Bool {
        (model.settings.checkGrammar || model.settings.suggestNext)
            && !model.settings.aiApps.isEmpty
    }

    var body: some View {
        SettingsPage {
            Section {
                HStack(spacing: 12) {
                    // Artwork as large as System Settings' pane header icons (`AppIcon`).
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: AppIcon.twoLine, height: AppIcon.twoLine)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: AppVersion.nameAndVersion)
                            .font(.headline)
                        if let updates {
                            Subtitle(Text(verbatim: UpdatesModel.lastCheckLine(updates.lastCheck)))
                        }
                        // D25: no line names the kind of build.
                        if Self.showsInstalledInputMethod {
                            switch installed {
                            case .unread: EmptyView()
                            case .notInstalled:
                                Subtitle(Text("Input method not installed")).layoutProbe(
                                    "installedBuild")
                            case .build(let build):
                                Subtitle(Text("Installed input method: \(build)")).layoutProbe(
                                    "installedBuild")
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    if let updates {
                        // Sparkle allows one check at a time.
                        Button("Check for Updates…") { updates.checkForUpdates() }
                            .disabled(!updates.canCheck)
                    }
                }
                .layoutProbe("firstRow")
                if let updates {
                    @Bindable var updates = updates
                    Toggle(isOn: $updates.automaticChecks) {
                        Text("Automatically check for updates")
                        // Matches SUScheduledCheckInterval and SUAllowsAutomaticUpdates (D7).
                        Text(
                            "When you open Lynk Key, at most once a day. Lynk Key asks you before installing."
                        )
                    }
                    .layoutProbe("autoCheck")
                    ReleaseChannelRow(updates: updates)
                }
            }

            Section {
                LabeledContent {
                    Button("Report a Problem…") { ReportWindowController.show(model: model) }
                } label: {
                    Text("Wrong text in an app")
                    Text(
                        "Or a word Lynk Key typed came out wrong. You review the report before it’s sent."
                    )
                }
                LabeledContent("Remove Lynk Key from this Mac") {
                    // The system's destructive button (D9); macOS 27.2 draws its text not red.
                    Button("Uninstall…", role: .destructive) {
                        actions?.confirmUninstall(in: NSApp.keyWindow)
                    }
                    .disabled(actions == nil || actions?.isUninstalling == true)
                }
            } header: {
                Text("Support")
            } footer: {
                // Wording fixed by docs/internal/UI.md (D8, N2).
                Subtitle(
                    model.settings.aiRefine && sendsWhileWriting
                        ? Text(
                            "Lynk Key sends text off your Mac when you ask to refine or translate it, and when you pause in the apps you turned on, to the AI you chose. The input method can’t go online; updates are the only other thing that does. Open source under the GPLv3 license."
                        )
                        : model.settings.aiRefine
                            ? Text(
                                "Lynk Key sends text off your Mac only when you ask to refine or translate it, to the AI you chose. The input method can’t go online; updates are the only other thing that does. Open source under the GPLv3 license."
                            )
                            : Text(
                                "Lynk Key never sends what you type off your Mac. The input method can’t go online; only the updater goes online, to download updates. Open source under the GPLv3 license."
                            ))
            }
        }
        #if DEBUG
            .onAppear {
                // `--capture-report` opens the window as the button does.
                if DebugCapture.reportDirectory != nil { ReportWindowController.show(model: model) }
            }
        #endif
        .task(id: actions?.installedChecks) {
            guard Self.showsInstalledInputMethod else { return }
            let url = InputMethodBundleFiles.standard().installedURL
            let build = await Task.detached { AppVersion.installedInputMethodBuild(at: url) }.value
            // A newer check replaced this task.
            guard !Task.isCancelled else { return }
            installed = build.map(InstalledRead.build) ?? .notInstalled
        }
    }
}

/// "Release channel" (D7; artboard SettingsAbout): Beta / Stable, Stable off until the
/// appcast has a stable release. The row shows only once an appcast has loaded (N5).
struct ReleaseChannelRow: View {
    let updates: UpdatesModel

    var body: some View {
        let channels = updates.channels
        if let stableExists = channels.stableReleaseExists, channels.channel != nil {
            LabeledContent {
                // `SegmentedPicker`: SwiftUI's `Picker` cannot turn one segment off.
                // Settings rows bind through key paths (`selection(updates)`), never
                // `Binding(get:set:)` with closures made here: such a closure is main-actor
                // isolated and checks its executor when called (SE-0423), and SwiftUI may
                // read the binding while NSHostingView renders off the main thread, where
                // the check traps.
                SegmentedPicker(
                    String(localized: "Release channel"),
                    selection: Self.selection(updates),
                    options: [
                        (.beta, String(localized: "Beta")), (.stable, String(localized: "Stable")),
                    ],
                    disabled: channels.canChoose(.stable) ? [] : [.stable],
                    fillsWidth: false, controlSize: .regular
                )
                .layoutProbe("channelControl")
            } label: {
                Text("Release channel")
                if stableExists {
                    Text(
                        "Beta: the latest builds, for trying out and giving feedback. Stable: finished releases only. If you switch to Stable, Lynk Key keeps the version you have until a newer stable release comes out."
                    )
                } else {
                    Text(
                        "Beta: the latest builds, for trying out and giving feedback. There is no stable release yet; once there is, you can choose the Stable channel."
                    )
                }
            }
            .layoutProbe("releaseChannel")
        }
    }
}

extension ReleaseChannelRow {
    /// The control's selection as a key-path binding (see `body`).
    static func selection(_ updates: UpdatesModel) -> Binding<ReleaseChannel> {
        @Bindable var updates = updates
        return $updates.channel
    }
}
