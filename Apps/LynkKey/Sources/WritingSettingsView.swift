import LynkKeyRefine
import LynkKeyShared
import SwiftUI

/// "Writing with AI" (D46): what the user asks for, what Lynk Key does while they write, and the
/// apps AI may read by itself.
struct WritingSettingsView: View {
    @Environment(SettingsModel.self) private var model
    @Environment(InputSourceStatus.self) private var inputSource
    /// The tools on this Mac; nil until the first look has ended.
    @State private var tools: [AITool]?

    init(tools: [AITool]? = nil) {
        _tools = State(initialValue: tools)
    }

    var body: some View {
        @Bindable var model = model
        let settings = model.settings
        let tool = settings.aiTool.flatMap(AITool.init(rawValue:)) ?? tools?.first
        SettingsPage {
            Section {
                Toggle(isOn: $model.settings[aiRefineWith: tool?.rawValue]) {
                    Text("Refine and translate")
                    Text("Select text, or press ⌃⇧R")
                }
                .disabled(tool == nil && !settings.aiRefine)
                .layoutProbe("firstRow")
                if let tool {
                    Picker(selection: $model.settings[aiToolOr: tool.rawValue]) {
                        ForEach(tools ?? [], id: \.rawValue) { Text(verbatim: $0.name) }
                        // Chosen earlier and gone since: shown, not replaced.
                        if let tools, !tools.contains(tool) {
                            Text("\(tool.name) (not found)").tag(tool.rawValue)
                        }
                    } label: {
                        Text("Use AI from")
                        // Which text goes where (D8): never less than what is sent.
                        Text(
                            "\(tool.name) gets the text, the text around it and the app’s name")
                    }
                } else if tools != nil {
                    Text(
                        "No AI tool found. Lynk Key works with Claude, Antigravity, Codex and DeepSeek."
                    )
                    .foregroundStyle(.secondary)
                }
            }

            Section(header: Text("While you write")) {
                Toggle(isOn: $model.settings.checkSpelling) {
                    Text("Check spelling")
                    Text("On this Mac only")
                }
                Toggle(isOn: $model.settings.checkGrammar) {
                    Text("Check grammar")
                }
                .disabled(!settings.aiRefine)
                Toggle(isOn: $model.settings.suggestNext) {
                    Text("Suggest the next words")
                    Text("Press Tab to take them")
                }
                .disabled(!settings.aiRefine)
            }

            if let tool, settings.aiRefine, settings.checkGrammar || settings.suggestNext {
                AIAppsSection(toolName: tool.name)
            }

            // macOS calls Lynk Key only while one of its sources is selected (D2).
            if settings.aiRefine || settings.checkSpelling, inputSource.isEnglishEnabled == false {
                Section {
                    LabeledContent {
                        Button("Add…") { SystemSettings.openInputSources() }
                    } label: {
                        Text("Writing in English")
                        Text("Add the source “Lynk – English” and use it instead of U.S.")
                    }
                }
            }
        }
        .task {
            guard tools == nil else { return }
            tools = await AIToolFinder.standard().installed()
        }
    }
}

/// "Apps AI can read": the apps whose text goes to the AI tool without being asked, in a card
/// that works as "App rules" does.
struct AIAppsSection: View {
    @Environment(SettingsModel.self) private var model
    let toolName: String
    @State private var isAdding = false
    @State private var selected: String?
    @FocusState private var focused: String?

    var body: some View {
        let apps = model.settings.aiApps
        let bar = ListEditBar(
            add: { isAdding = true },
            remove: selected.flatMap { id in apps.contains(id) ? { remove(id) } : nil },
            removeLabel: Text("Remove App"))
        Section {
            if apps.isEmpty {
                Text("No apps yet. Click + to add one.")
                    .listEditBar(bar)
            } else {
                ForEach(apps, id: \.self) { app in
                    let name = AppDirectory.name(for: app)
                    HStack(spacing: 8) {
                        AppIcon(bundleID: app, size: AppIcon.singleLine)
                        Text(verbatim: name)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .modifier(
                        RowSelection(
                            name: name, isSelected: app == selected, hasFocus: app == focused)
                    )
                    .focusable()
                    .focusEffectDisabled()
                    .focused($focused, equals: app)
                    .onTapGesture { focused = app }
                    .onDeleteCommand { remove(app) }
                    .contextMenu {
                        Button("Remove App", role: .destructive) { remove(app) }
                    }
                    .accessibilityActions {
                        Button("Remove App") { remove(app) }
                    }
                    .listEditBar(app == apps.last ? bar : nil)
                }
            }
        } header: {
            SectionHeader(
                title: Text("Apps AI can read"),
                description: Text(
                    "When you pause in these apps, what you are writing goes to \(toolName)."))
        }
        .onChange(of: focused) { _, app in
            if let app { selected = app }
        }
        .sheet(isPresented: $isAdding) {
            AddAppRuleSheet(purpose: .ai)
        }
    }

    private func remove(_ app: String) {
        model.settings.aiApps.removeAll { $0 == app }
        if selected == app { selected = nil }
        if focused == app { focused = nil }
    }
}
