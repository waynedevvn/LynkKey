import AppKit
import LynkKeyShared
import SwiftUI

/// The shortcuts, for those who like them: everything here also has a button.
struct ShortcutsTab: View {
    @Environment(SettingsModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Section {
            ForEach(Shortcuts.Job.allCases, id: \.self) { job in
                SettingRow(tile: job.tile, title: Text(job.title)) {
                    ShortcutRecorder(job: job, shortcuts: $model.settings.shortcuts)
                }
                .layoutProbe(job == .help ? "firstRow" : "shortcut-\(job.rawValue)")
            }
        } header: {
            SectionHeader(
                title: Text("Shortcuts"),
                description: Text("Click one, then press the new keys. Delete turns it off."))
        } footer: {
            if model.settings.shortcuts != .standard {
                HStack {
                    Spacer()
                    Button("Restore Defaults") { model.settings.shortcuts = .standard }
                }
            }
        }

        Section {
            SettingRow(
                tile: Tile(.key, .gray), title: Text("Switch Vietnamese and English")
            ) {
                ShortcutValue(reading: InputSourceShortcut.read())
                Button("Change…") { SystemSettings.openKeyboard() }
            }
        } header: {
            Text("Kept by macOS").chosenTypeface(.headline)
        }
    }
}

extension Shortcuts.Job {
    var title: LocalizedStringResource {
        switch self {
        case .help: "Help with selected text"
        case .translate: "Translate what I select"
        case .area: "Translate a part of the screen"
        }
    }

    fileprivate var tile: Tile {
        switch self {
        case .help: Tile(.selection, .purple)
        case .translate: Tile(.translate, .orange)
        case .area: Tile(.area, .pink)
        }
    }
}

/// Shows a shortcut, and takes the next keys pressed once clicked.
private struct ShortcutRecorder: View {
    let job: Shortcuts.Job
    @Binding var shortcuts: Shortcuts
    @State private var keys: Any?
    @State private var problem: Shortcuts.Refusal?

    private var isRecording: Bool { keys != nil }

    var body: some View {
        HStack(spacing: 10) {
            if let problem {
                Text(problem.words).typeface(.callout).foregroundStyle(.orange).lineLimit(1)
            }
            Button {
                isRecording ? stop() : start()
            } label: {
                HStack(spacing: 4) {
                    if isRecording {
                        Text("Press keys…").foregroundStyle(.secondary)
                    } else if let shortcut = shortcuts[job] {
                        ForEach(shortcut.caps, id: \.self) { Keycap($0) }
                    } else {
                        Text("Off").foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 6)
                .frame(minWidth: 104, minHeight: 32)
                .background(
                    .primary.opacity(isRecording ? 0.08 : 0.04),
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(.tint, lineWidth: isRecording ? 2 : 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(job.title))
            .accessibilityValue(Text(verbatim: shortcuts[job]?.caps.joined(separator: " ") ?? ""))
        }
        .onDisappear(perform: stop)
        .onReceive(
            NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)
        ) { _ in stop() }
        .onReceive(NotificationCenter.default.publisher(for: Self.began)) { note in
            if note.object as? String != job.rawValue { stop() }
        }
    }

    /// One at a time.
    private static let began = Notification.Name("ShortcutRecorderBegan")

    private func start() {
        NotificationCenter.default.post(name: Self.began, object: job.rawValue)
        problem = nil
        SettingsStore.appGroup()?.postRecording(true)
        keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated { take(event) }
            return nil
        }
    }

    private func stop() {
        guard let keys else { return }
        NSEvent.removeMonitor(keys)
        self.keys = nil
        problem = nil
        SettingsStore.appGroup()?.postRecording(false)
    }

    private func take(_ event: NSEvent) {
        let isPlain = event.modifierFlags.isDisjoint(with: [.control, .option, .shift, .command])
        switch event.keyCode {
        case 53 where isPlain: return stop()
        case 51 where isPlain, 117 where isPlain:
            shortcuts[job] = nil
            return stop()
        default: break
        }
        // What is printed on the key, not what ⇧ makes of it.
        let character = event.characters(byApplyingModifiers: [])?.unicodeScalars.first.map {
            Int($0.value)
        }
        guard
            let name = InputSourceShortcut.keyName(
                character: character ?? 0, keyCode: Int(event.keyCode))
        else { return }
        let new = KeyShortcut(keyCode: event.keyCode, key: name, flags: event.modifierFlags)
        problem = shortcuts.refusal(of: new, for: job)
        guard problem == nil else { return }
        shortcuts[job] = new
        stop()
    }
}

extension Shortcuts.Refusal {
    fileprivate var words: LocalizedStringResource {
        switch self {
        case .needsControl: "Add ⌃"
        case .taken: "Already used above"
        }
    }
}
