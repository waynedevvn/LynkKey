import AppKit
import LynkKeyShared
import SwiftUI

/// "AI Services" (D46): who is asked. The AI of this Mac needs nothing; the others need a key.
struct AIServicesView: View {
    @Environment(SettingsModel.self) private var model
    @State private var thisMac: ThisMacAI
    @State private var editing: Editing?

    init(thisMac: ThisMacAI? = nil) {
        _thisMac = State(initialValue: thisMac ?? .now)
    }

    enum Editing: Identifiable {
        case new
        case service(AIService)
        var id: String {
            switch self {
            case .new: ""
            case .service(let service): service.id
            }
        }
    }

    var body: some View {
        let settings = model.settings
        SettingsPage {
            Section {
                PaneHeader(
                    .services,
                    Text("Choose who corrects, rewrites and translates for you."))
            }

            Section {
                ServiceRow(
                    title: Text("This Mac"), isUsed: settings.aiService == nil,
                    isEnabled: thisMac == .ready,
                    detail: thisMac == .ready
                        ? Text("Free, works offline. Corrects and suggests words only.")
                        : thisMac == .off
                            ? Text("Turn on Apple Intelligence to use it.")
                            : Text("Needs Apple Intelligence, which this Mac doesn’t have."),
                    tile: SymbolTile(
                        symbol: "desktopcomputer", color: .systemGray, size: 26),
                    use: { model.settings.aiServiceID = nil }
                ) {
                    if thisMac == .off {
                        Button("Turn On…") { SystemSettings.openAppleIntelligence() }
                    }
                }
                ForEach(settings.aiServices) { service in
                    ServiceRow(
                        title: Text(verbatim: service.name),
                        isUsed: settings.aiService?.id == service.id, isEnabled: true,
                        detail: Text(verbatim: service.model),
                        tile: ServiceTile(service: service),
                        use: { model.settings.aiServiceID = service.id }
                    ) {
                        DetailsButton { editing = .service(service) }
                    }
                }
            } footer: {
                HStack(alignment: .top) {
                    if let service = settings.aiService {
                        // Which text goes where (D8): never less than what is sent.
                        Subtitle(
                            Text(
                                "\(service.name) gets the text you work on, the text around it and the app’s name."
                            ))
                    } else {
                        Subtitle(Text("Nothing leaves this Mac."))
                    }
                    Spacer(minLength: 16)
                    Button("Add Service…") { editing = .new }
                }
                .padding(.top, 4)
            }
        }
        .sheet(item: $editing) { editing in
            switch editing {
            case .new: ServiceSheet(service: nil)
            case .service(let service): ServiceSheet(service: service)
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
        ) { _ in
            thisMac = .now
        }
    }
}

/// One service: a click uses it.
private struct ServiceRow<Tile: View, Trailing: View>: View {
    let title: Text
    let isUsed: Bool
    let isEnabled: Bool
    let detail: Text
    let tile: Tile
    let use: () -> Void
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 10) {
            Button(action: use) {
                HStack(spacing: 10) {
                    Image(systemName: isUsed ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 17))
                        .foregroundStyle(isUsed ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                    tile.opacity(isEnabled ? 1 : 0.5)
                    VStack(alignment: .leading, spacing: 1) {
                        title
                        detail.font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!isEnabled)
            .accessibilityAddTraits(isUsed ? .isSelected : [])
            trailing
        }
    }
}

/// Adds a service, or changes one: the key is tried before anything is kept.
struct ServiceSheet: View {
    @Environment(SettingsModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let service: AIService?

    @State private var preset: ServicePreset?
    @State private var name: String
    @State private var address: String
    @State private var key = ""
    @State private var chosenModel: String
    @State private var models: [String] = []
    @State private var problem: RefineProblem?
    @State private var isWorking = false

    init(service: AIService?) {
        self.service = service
        let preset = service.map(ServicePreset.of) ?? .deepseek
        _preset = State(initialValue: preset)
        _name = State(initialValue: service?.name ?? "")
        _address = State(initialValue: service?.address ?? "")
        _chosenModel = State(initialValue: service?.model ?? "")
    }

    private var isReady: Bool {
        !isWorking && (service != nil || !key.isEmpty)
            && (preset != nil || (!name.isEmpty && !address.isEmpty))
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    if service == nil {
                        Picker("Service", selection: $preset) {
                            ForEach(ServicePreset.allCases) {
                                Text(verbatim: $0.name).tag(ServicePreset?.some($0))
                            }
                            Divider()
                            Text("Other…").tag(ServicePreset?.none)
                        }
                    }
                    if preset == nil {
                        TextField("Name", text: $name, prompt: Text("My service"))
                        TextField(
                            "Address", text: $address, prompt: Text(verbatim: "https://…/v1"))
                    }
                    SecureField(
                        "API key", text: $key,
                        prompt: service == nil ? Text("Paste it here") : Text("Saved"))
                    if service != nil || preset == nil {
                        modelRow
                    }
                } header: {
                    Text(service == nil ? "Add AI Service" : "\(service?.name ?? "")")
                        .font(.headline)
                        .foregroundStyle(.primary)
                } footer: {
                    HStack(alignment: .firstTextBaseline) {
                        if let problem {
                            Label {
                                Text(problem.words)
                            } icon: {
                                Image(systemName: "exclamationmark.triangle.fill")
                            }
                            .foregroundStyle(.red)
                        } else {
                            Subtitle(Text("Your key stays in this Mac’s Keychain."))
                        }
                        Spacer()
                        if let preset {
                            Link("Get a Key…", destination: preset.keyPage)
                        }
                    }
                    .font(.subheadline)
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)
            HStack {
                if let service {
                    Button("Remove", role: .destructive) { remove(service) }
                }
                Spacer()
                if isWorking { ProgressView().controlSize(.small) }
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(service == nil ? "Add" : "Save") { Task { await save() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!isReady)
            }
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: 440)
        .disabled(isWorking)
        .task {
            guard let service, case .models(let found) = await ServiceHelper.ask(.models(service))
            else { return }
            models = found
        }
    }

    /// Few enough models are a menu; OpenRouter has hundreds, and some services tell none.
    @ViewBuilder private var modelRow: some View {
        if (1...60).contains(models.count) {
            Picker("Model", selection: $chosenModel) {
                ForEach(models, id: \.self) { Text(verbatim: $0) }
                if !models.contains(chosenModel) {
                    Text(verbatim: chosenModel).tag(chosenModel)
                }
            }
        } else {
            TextField(
                "Model", text: $chosenModel,
                prompt: service == nil ? Text("Chosen for you") : Text(verbatim: ""))
        }
    }

    private func save() async {
        isWorking = true
        problem = nil
        let new = AIService(
            id: service?.id ?? UUID().uuidString,
            name: preset?.name ?? name, address: preset?.address ?? address,
            model: service == nil && preset != nil ? "" : chosenModel)
        let reply = await ServiceHelper.ask(
            .save(new, key: key.isEmpty ? nil : key, preferring: preset?.models ?? []))
        isWorking = false
        switch reply {
        case .saved(let saved):
            model.settings.upsert(saved)
            dismiss()
        case .failed(let failure): problem = failure
        case .models, .removed: problem = .failed
        }
    }

    private func remove(_ service: AIService) {
        model.settings.removeService(service.id)
        Task { _ = await ServiceHelper.ask(.remove(id: service.id)) }
        dismiss()
    }
}

extension RefineProblem {
    fileprivate var words: LocalizedStringKey {
        switch self {
        case .wrongKey: "This key doesn’t work."
        case .noCredit: "This account is out of credit."
        case .offline: "Can’t reach the service."
        case .noService, .failed: "That didn’t work. Check the details."
        }
    }
}
