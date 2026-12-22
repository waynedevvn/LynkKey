import DauRefine
import DauShared
import SwiftUI

/// "Writing with AI" on the Smart Typing page (D46): the switch, the AI tool, and the way to
/// the English source (D2).
struct RefineSettingsSection: View {
    @Binding var settings: DauSettings
    /// The tools on this Mac; nil until the first look has ended.
    @State private var tools: [AITool]?

    init(settings: Binding<DauSettings>, tools: [AITool]? = nil) {
        _settings = settings
        _tools = State(initialValue: tools)
    }

    var body: some View {
        Section(header: Text("Writing with AI")) {
            Toggle(isOn: isOn) {
                HStack(spacing: 6) {
                    Text("Refine and translate")
                    NewBadge()
                }
                // Which text goes where (D8): never less than what is sent.
                if let tool {
                    Text(
                        "Press ⌃⇧R while writing, or the button beside selected text. Dấu sends that text, the text around it and the app’s name to \(tool.name)."
                    )
                } else if tools != nil {
                    Text(
                        "No AI tool found. Dấu works with Claude, Antigravity, Codex and DeepSeek.")
                }
            }
            .disabled(tool == nil && !settings.aiRefine)
            Toggle(isOn: $settings.checkSpelling) {
                Text("Check spelling while writing")
                Text("On this Mac only.")
            }
            if settings.aiRefine {
                if let tools, !tools.isEmpty {
                    Picker("Use AI from", selection: chosen) {
                        ForEach(tools, id: \.self) { Text(verbatim: $0.name).tag($0) }
                        // Chosen earlier and gone since: shown, not replaced.
                        if let tool, !tools.contains(tool) {
                            Text("\(tool.name) (not found)").tag(tool)
                        }
                    }
                }
                if let tool {
                    Toggle(isOn: $settings.checkGrammar) {
                        Text("Check grammar while writing")
                        Text(
                            "Sends the paragraph, the text around it and the app’s name to \(tool.name) when you pause."
                        )
                    }
                    Toggle(isOn: $settings.suggestNext) {
                        Text("Suggest the next words")
                        Text(
                            "Press Tab to take them. Sends the paragraph, the text around it and the app’s name to \(tool.name) when you pause."
                        )
                    }
                    if settings.checkGrammar || settings.suggestNext {
                        LabeledContent {
                            Text("\(settings.aiApps.count) apps")
                        } label: {
                            Text("Apps")
                            Text("Turn an app on from Dấu’s menu in the menu bar.")
                        }
                    }
                }
                LabeledContent {
                    Button("Add…") { SystemSettings.openInputSources() }
                } label: {
                    Text("Writing in English")
                    Text("Add the source “Dấu – English” and use it instead of U.S.")
                }
            }
        }
        .task {
            guard tools == nil else { return }
            tools = await AIToolFinder.standard().installed()
        }
    }

    /// The chosen tool, else the first one found.
    private var tool: AITool? {
        settings.aiTool.flatMap(AITool.init(rawValue:)) ?? tools?.first
    }

    /// Turning it on keeps the tool the sentence names, so a tool installed later does not
    /// take its place.
    private var isOn: Binding<Bool> {
        Binding(
            get: { settings.aiRefine },
            set: { on in
                var new = settings
                new.aiRefine = on
                if on { new.aiTool = tool?.rawValue }
                settings = new
            })
    }

    private var chosen: Binding<AITool> {
        Binding(
            get: { tool ?? .claude },
            set: { settings.aiTool = $0.rawValue })
    }
}
