import LynkKeyShared
import SwiftUI

/// "Writing with AI" (D46): what the user asks for, what Lynk Key does while they write, and the
/// apps AI may read by itself.
struct WritingSettingsView: View {
    @Environment(SettingsModel.self) private var model
    @Environment(InputSourceStatus.self) private var inputSource

    var body: some View {
        @Bindable var model = model
        let settings = model.settings
        SettingsPage {
            Section {
                PaneHeader(
                    section: .writing,
                    summary: Text("Correct, rewrite, translate and write, right where you type.")
                ) {
                    Toggle(isOn: $model.settings.aiRefine) { Text("Writing with AI") }
                        .labelsHidden()
                }
                LabeledContent {
                    HStack(spacing: 4) { ForEach(["⌃", "⇧", "R"], id: \.self) { Keycap($0) } }
                } label: {
                    Text("Open the menu")
                    Text("Or select text and click the button beside it")
                }
                PageLink(title: Text("Use AI from"), section: .services) {
                    if let service = settings.aiService {
                        Text(verbatim: service.name)
                    } else {
                        Text("This Mac")
                    }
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

            if settings.aiRefine, settings.checkGrammar || settings.suggestNext {
                AIAppsSection(serviceName: settings.aiService?.name)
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
    }
}

/// "Apps AI can read": the apps whose text the AI reads without being asked, in a card
/// that works as "App rules" does.
struct AIAppsSection: View {
    @Environment(SettingsModel.self) private var model
    /// Nil when the AI of this Mac is used.
    let serviceName: String?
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
                description: serviceName.map {
                    Text("When you pause in these apps, what you are writing goes to \($0).")
                } ?? Text("When you pause in these apps. Nothing leaves this Mac."))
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
