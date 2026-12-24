import AppKit
import LynkKeyShared
import SwiftUI

/// Who is asked, where it may read by itself, and what makes its answers the user's own.
struct AITab: View {
    @Environment(SettingsModel.self) private var model
    @State private var form: Subject?
    @State private var word = ""
    @State private var isChoosingApps = false
    /// Set when the user came here to add a service.
    @Binding var adds: Bool

    /// The service the sheet is about.
    enum Subject: Identifiable {
        case new
        case edit(AIService)

        var service: AIService? { if case .edit(let service) = self { service } else { nil } }
        var id: String { service?.id ?? "new" }
    }

    var body: some View {
        @Bindable var model = model
        let settings = model.settings
        Section {
            row(isUsed: settings.aiService == nil) {
                model.settings.aiServiceID = nil
            } label: {
                SettingRow(
                    tile: Tile(.thisMac, .gray), title: Text("This Mac"), detail: Self.thisMac
                ) { EmptyView() }
            } trailing: {
                if ThisMacAI.now == .off {
                    Button("Turn On…") { SystemSettings.openAppleIntelligence() }
                }
            }
            .layoutProbe("firstRow")
            ForEach(settings.aiServices) { service in
                row(isUsed: settings.aiService?.id == service.id) {
                    model.settings.aiServiceID = service.id
                } label: {
                    SettingRow(
                        tile: Tile(.service, .indigo), title: Text(verbatim: service.name),
                        detail: Text(verbatim: service.model)
                    ) { EmptyView() }
                } trailing: {
                    Button("Edit…") { form = .edit(service) }
                }
            }
            HStack {
                Spacer()
                Button("Add a Service…") { form = .new }
            }
        } footer: {
            Subtitle(
                settings.aiService.map {
                    Text(
                        "\($0.name) gets the text you ask about, the text around it and the app’s name."
                    )
                } ?? Text("Nothing leaves this Mac."))
        }
        .sheet(item: $form) { form in ServiceForm(service: form.service) }
        .onChange(of: adds, initial: true) {
            guard adds else { return }
            (form, adds) = (.new, false)
        }

        if let service = settings.aiService,
            settings.checkGrammar || settings.suggestNext || settings.suggestVersions
        {
            Section {
                SettingRow(
                    tile: Tile(.reader, .teal),
                    title: Text("Where \(service.name) may read as I write"),
                    detail: settings.aiApps.isEmpty
                        ? Text("No app yet. The AI of this Mac does it.")
                        : Text(
                            verbatim: settings.aiApps.map { AppDirectory.name(for: $0) }
                                .formatted(.list(type: .and)))
                ) { Button("Choose Apps…") { isChoosingApps = true } }
            }
            .sheet(isPresented: $isChoosingApps) { ReadableAppsSheet(service: service.name) }
        }

        Section {
            TextField(
                "My writing style (optional)", text: $model.settings.voice,
                prompt: Text("For example: short, friendly, no exclamation marks"),
                axis: .vertical
            )
            .labelsHidden()
            .lineLimit(2...6)
            .multilineTextAlignment(.leading)
        } header: {
            SectionHeader(
                title: Text("My writing style (optional)"),
                description: Text("The AI writes this way when it rewrites or drafts for you."))
        }

        Section {
            TextField(
                "My name in chats (optional)", text: $model.settings.chatName,
                prompt: Text("As others see it")
            )
            .labelsHidden()
            .multilineTextAlignment(.leading)
        } header: {
            SectionHeader(
                title: Text("My name in chats (optional)"),
                description: Text("So Lynk knows which messages are yours in a group."))
        }

        Section {
            if !settings.ownWords.isEmpty {
                ScrollView {
                    WrappingHStack(spacing: 6) {
                        ForEach(settings.ownWords, id: \.self) { word in
                            Button {
                                model.settings.ownWords.removeAll { $0 == word }
                            } label: {
                                HStack(spacing: 5) {
                                    Text(verbatim: word)
                                    Image(systemName: "xmark").imageScale(.small)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .accessibilityLabel(Text("Remove “\(word)”"))
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 96)
                .fixedSize(horizontal: false, vertical: settings.ownWords.count < 12)
            }
            TextField("New word", text: $word, prompt: Text("For example: Lynk Key"))
                .labelsHidden()
                .multilineTextAlignment(.leading)
                .onSubmit {
                    model.settings.learn(word)
                    word = ""
                }
        } header: {
            SectionHeader(
                title: Text("Words never marked as mistakes (optional)"),
                description: Text("Names, products, jargon. Press Return after each."))
        }
    }

    private static var thisMac: Text {
        switch ThisMacAI.now {
        case .ready: Text("Free, works offline. Corrects and suggests words.")
        case .off: Text("Turn on Apple Intelligence to use it.")
        case .none: Text("Needs Apple Intelligence, which this Mac doesn’t have.")
        }
    }

    /// The one in use has a checkmark, as in the system's lists of networks and languages.
    private func row(
        isUsed: Bool, use: @escaping () -> Void, @ViewBuilder label: () -> some View,
        @ViewBuilder trailing: () -> some View
    ) -> some View {
        HStack(spacing: 8) {
            Button(action: use) {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark").fontWeight(.semibold)
                        .foregroundStyle(.tint)
                        .opacity(isUsed ? 1 : 0)
                    label()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isUsed ? .isSelected : [])
            trailing()
        }
    }
}

/// Which apps the AI may read by itself.
private struct ReadableAppsSheet: View {
    @Environment(SettingsModel.self) private var model
    @Environment(\.dismiss) private var close
    let service: String
    /// Kept as they were when the sheet opened, so a row does not jump when switched.
    @State private var apps: [String] = []

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            Form {
                Section {
                    ForEach(apps, id: \.self) { app in
                        Toggle(isOn: $model.settings[aiReads: app]) {
                            HStack(spacing: 10) {
                                AppIcon(bundleID: app, size: 24)
                                Text(verbatim: AppDirectory.name(for: app)).lineLimit(1)
                            }
                        }
                    }
                } header: {
                    SectionHeader(
                        title: Text("Where \(service) may read as I write"),
                        description: Text(
                            "Elsewhere the AI of this Mac does it, and nothing is sent."))
                }
            }
            .formStyle(.grouped)
            HStack {
                Text("Open an app to see it here.").typeface(.callout).foregroundStyle(.secondary)
                Spacer()
                Button("Done") { close() }.keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(20)
        }
        .frame(width: 440, height: 480)
        .onAppear { apps = Self.apps(model.settings.aiApps) }
    }

    /// The apps chosen, then those open now: the ones the user is likely to write in.
    @MainActor private static func apps(_ chosen: [String]) -> [String] {
        let open = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0 != .current }
            .compactMap(\.bundleIdentifier)
            .filter {
                !chosen.contains($0) && $0 != "com.apple.finder"
                    && $0 != Bundle.main.bundleIdentifier
            }
            .sorted { AppDirectory.name(for: $0) < AppDirectory.name(for: $1) }
        return chosen + open
    }
}

extension LynkKeySettings {
    /// Whether the AI may read what is written in `app` without being asked.
    subscript(aiReads app: String) -> Bool {
        get { aiApps.contains(app) }
        set {
            aiApps.removeAll { $0 == app }
            if newValue { aiApps.append(app) }
        }
    }
}

/// Address, key and model of a service. A known one fills in all but the key, which also tells whose
/// it is; everything can be changed.
struct ServiceForm: View {
    @Environment(SettingsModel.self) private var model
    @Environment(\.dismiss) private var close
    let service: AIService?

    @State private var preset: ServicePreset?
    @State private var name: String
    @State private var address: String
    @State private var key = ""
    @State private var chosenModel: String
    @State private var models: [String]
    @State private var problem: RefineProblem?
    @State private var isWorking = false

    init(service: AIService?) {
        self.service = service
        let preset = service.map(ServicePreset.of) ?? .deepseek
        _preset = State(initialValue: preset)
        _name = State(initialValue: service?.name ?? preset?.name ?? "")
        _address = State(initialValue: service?.address ?? preset?.address ?? "")
        _chosenModel = State(initialValue: service?.model ?? preset?.models.first ?? "")
        _models = State(initialValue: preset?.models ?? [])
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    if service == nil {
                        Picker("Service", selection: $preset) {
                            ForEach(ServicePreset.allCases) {
                                Text(verbatim: $0.name).tag(Optional($0))
                            }
                            Divider()
                            Text("Other").tag(ServicePreset?.none)
                        }
                    }
                    if preset == nil {
                        TextField("Name", text: $name, prompt: Text("My service"))
                    }
                    TextField(
                        "URL", text: $address, prompt: Text(verbatim: "https://api.example.com/v1")
                    )
                    .autocorrectionDisabled()
                    SecureField(
                        "API key", text: $key,
                        prompt: service == nil ? Text("Paste it here") : Text("Saved"))
                    LabeledContent("Model") {
                        HStack(spacing: 6) {
                            TextField("Model", text: $chosenModel, prompt: Text("Chosen for you"))
                                .labelsHidden()
                                .autocorrectionDisabled()
                            if !models.isEmpty {
                                Menu {
                                    ForEach(models, id: \.self) { name in
                                        Button {
                                            chosenModel = name
                                        } label: {
                                            Text(verbatim: name)
                                        }
                                    }
                                } label: {
                                    Image(systemName: "chevron.up.chevron.down")
                                }
                                .menuIndicator(.hidden)
                                .fixedSize()
                                .accessibilityLabel(Text("Model"))
                            }
                        }
                    }
                } header: {
                    Text(service == nil ? "Add a Service" : "Edit Service")
                        .chosenTypeface(.headline)
                } footer: {
                    if let problem {
                        Label {
                            Text(problem.words)
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.yellow)
                        }
                        .typeface(.callout)
                    } else if let preset {
                        Link(destination: preset.keyPage) { Text("Get a key from \(preset.name)") }
                            .buttonStyle(.link)
                            .typeface(.callout)
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)
            HStack {
                if let service {
                    Button("Remove", role: .destructive) {
                        model.settings.removeService(service.id)
                        Task { _ = await ServiceHelper.ask(.remove(id: service.id)) }
                        close()
                    }
                }
                Spacer()
                if isWorking { ProgressView().controlSize(.small) }
                Button("Cancel") { close() }.keyboardShortcut(.cancelAction)
                Button(service == nil ? "Connect" : "Save") { Task { await save() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(
                        address.isEmpty || (service == nil && key.isEmpty)
                            || (preset == nil && name.isEmpty))
            }
            .controlSize(.large)
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: 460)
        .disabled(isWorking)
        .onChange(of: preset) { take(preset) }
        .onChange(of: key) { keyChanged() }
        .task { if service != nil { await findModels() } }
    }

    private func take(_ choice: ServicePreset?) {
        name = choice?.name ?? ""
        address = choice?.address ?? ""
        models = choice?.models ?? []
        chosenModel = models.first ?? ""
        problem = nil
        if !key.isEmpty { Task { await findModels() } }
    }

    /// A key pasted tells whose it is, and opens the list of models.
    private func keyChanged() {
        problem = nil
        guard key.count > 15 else { return }
        if service == nil, let found = ServicePreset.guess(key), found != preset {
            preset = found
        } else {
            Task { await findModels() }
        }
    }

    private var entered: AIService {
        AIService(
            id: service?.id ?? "new", name: name,
            address: address.trimmingCharacters(in: .whitespaces),
            model: chosenModel.trimmingCharacters(in: .whitespaces))
    }

    private func findModels() async {
        let asked = entered
        guard
            case .models(let found) = await ServiceHelper.ask(
                .models(asked, key: key.isEmpty ? nil : key)),
            asked.address == entered.address, !found.isEmpty
        else { return }
        models = Array(found.prefix(300))
        if chosenModel.isEmpty { chosenModel = found[0] }
    }

    private func save() async {
        isWorking = true
        problem = nil
        var new = entered
        if service == nil { new.id = UUID().uuidString }
        let reply = await ServiceHelper.ask(
            .save(new, key: key.isEmpty ? nil : key, preferring: preset?.models ?? []))
        isWorking = false
        switch reply {
        case .saved(let saved):
            model.settings.upsert(saved)
            close()
        case .failed(let failure): problem = failure
        default: problem = .failed
        }
    }
}

extension ServicePreset {
    /// Whose key it is, from how it begins; nil when that does not tell.
    static func guess(_ key: String) -> ServicePreset? {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if key.hasPrefix("sk-ant-") { return .claude }
        if key.hasPrefix("sk-or-") { return .openRouter }
        if key.hasPrefix("AIza") || key.hasPrefix("AQ.") { return .gemini }
        if key.hasPrefix("sk-proj-") || key.hasPrefix("sk-svcacct-") { return .openAI }
        return nil
    }
}
