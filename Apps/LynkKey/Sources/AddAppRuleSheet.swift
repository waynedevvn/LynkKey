import AppKit
import LynkKeyShared
import SwiftUI
import UniformTypeIdentifiers
import os

/// "Add App Rule" sheet (mockup "SettingsAppsAdd"): the apps without a stored rule and the
/// rule's one setting (D5), built from system parts as System Settings builds its sheets
/// (D9; docs/internal/research/SystemSettingsReference.md, "Sheet").
///
/// `.ai` adds to the apps AI may read (D46): the same sheet without a setting.
struct AddAppRuleSheet: View {
    enum Purpose { case rule, ai }
    var purpose = Purpose.rule

    @Environment(SettingsModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var candidates: [AppCandidate] = []
    @State private var selection: AppCandidate.ID?
    @State private var underline = false

    static let width: CGFloat = 470
    /// The mockup's list card.
    static let listHeight: CGFloat = 188
    /// The search field's size is the one `searchable` has in a sheet.
    static let margin: CGFloat = 20
    static let headerToCard: CGFloat = 10
    static let cardGap: CGFloat = 10
    static let searchWidth: CGFloat = 183
    static let searchHeight: CGFloat = 24

    private var visibleCandidates: [AppCandidate] {
        AppCandidate.matching(candidates, query: query)
    }

    /// The selection while it is on screen: "Add" and Return add only a visible app.
    private var visibleSelection: AppCandidate.ID? {
        AppCandidate.selection(selection, among: visibleCandidates)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Not `searchable`: it puts the field in a toolbar band apart from the title
            // (`SheetSearchField`).
            HStack {
                (purpose == .rule ? Text("Add App Rule") : Text("Add App"))
                    .typeface(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                SheetSearchField(text: $query, prompt: String(localized: "Search Applications"))
                    .frame(width: Self.searchWidth, height: Self.searchHeight)
            }
            .padding([.horizontal, .top], Self.margin)
            // Outside the Form: a List nested in a grouped Form cannot scroll.
            GroupBox {
                List(visibleCandidates, selection: $selection) { candidate in
                    row(candidate)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .accessibilityLabel(Text("Apps"))
            }
            .frame(height: Self.listHeight)
            .padding(.horizontal, Self.margin)
            .padding(.top, Self.headerToCard)
            if purpose == .rule { underlineChoice } else { Spacer().frame(height: Self.margin) }
        }
        .frame(width: Self.width)
        // A query that hides the selected app clears the selection.
        .onChange(of: query) { selection = visibleSelection }
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button("Choose Another App…", action: chooseApp)
            }
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Add", action: add)
                    .keyboardShortcut(.defaultAction)
                    .disabled(visibleSelection == nil)
            }
        }
        .task { await loadApps() }
    }

    private var underlineChoice: some View {
        Form {
            Section {
                Picker("While typing", selection: $underline) {
                    Text("No Underline").tag(false)
                    Text("Underline").tag(true)
                }
                .pickerStyle(.segmented)
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        // The grouped Form starts its card 20 below its top; pull it up so the cards are
        // `cardGap` apart.
        .contentMargins(.top, Self.cardGap - 20, for: .scrollContent)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ candidate: AppCandidate) -> some View {
        HStack {
            Image(nsImage: candidate.icon)
                .resizable()
                .frame(width: AppIcon.singleLine, height: AppIcon.singleLine)
                .accessibilityHidden(true)
            Text(verbatim: candidate.name)
                .lineLimit(1)
            if candidate.suggested, purpose == .rule {
                Chip(Text("Suggested"), height: 20, fontSize: 11)
            }
        }
        .tag(candidate.id)
    }

    /// Apps in the Applications folders plus running apps, without the ones that
    /// are in the list already and without Lynk Key itself.
    private func loadApps() async {
        let listed = Set(
            purpose == .rule
                ? model.settings.appRules.map(\.bundleID) : model.settings.aiApps)
        let list = model.compatibility
        let own = Bundle.main.bundleIdentifier
        var running: [AppListing] = []
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            if let id = app.bundleIdentifier, let url = app.bundleURL {
                running.append(
                    AppListing(bundleID: id, name: AppDirectory.name(at: url), path: url.path))
            }
        }
        let installed = await Task.detached(priority: .userInitiated) { AppListing.installed() }
            .value
        var seen = Set<String>()
        candidates = (installed + running)
            .filter {
                $0.bundleID != own && !listed.contains($0.bundleID)
                    && seen.insert($0.bundleID).inserted
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            .map {
                AppCandidate(
                    bundleID: $0.bundleID, name: $0.name,
                    icon: NSWorkspace.shared.icon(forFile: $0.path),
                    suggested: list.suggestion(for: $0.bundleID) != nil)
            }
    }

    /// Picks any app with the system open panel; only the bundle ID is kept.
    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.prompt = String(localized: "Choose")
        if purpose == .rule {
            panel.message = String(localized: "Choose an app that needs its own rule")
        }
        guard panel.runModal() == .OK, let url = panel.url,
            let id = Bundle(url: url)?.bundleIdentifier
        else { return }
        if !candidates.contains(where: { $0.bundleID == id }) {
            candidates.insert(
                AppCandidate(
                    bundleID: id, name: AppDirectory.name(at: url),
                    icon: NSWorkspace.shared.icon(forFile: url.path),
                    suggested: model.compatibility.suggestion(for: id) != nil),
                at: 0)
        }
        query = ""
        selection = id
    }

    /// Stores the app; a rule for one of the compatibility list keeps its "Suggested" chip.
    private func add() {
        guard let id = visibleSelection, let candidate = candidates.first(where: { $0.id == id })
        else { return }
        switch purpose {
        case .rule:
            model.settings.upsert(
                AppRule(
                    bundleID: candidate.bundleID, displayName: candidate.name,
                    underline: underline, source: candidate.suggested ? .suggested : .user))
        case .ai:
            if !model.settings.aiApps.contains(id) { model.settings.aiApps.append(id) }
        }
        dismiss()
    }
}

struct AppCandidate: Identifiable {
    let bundleID: String
    let name: String
    let icon: NSImage
    /// In the compatibility list: shown with the "Suggested" chip.
    var suggested = false
    var id: String { bundleID }

    /// The candidates whose name or bundle ID contains `query`, ignoring case and
    /// diacritics (`searchContains`); all of them for an empty query.
    static func matching(_ candidates: [AppCandidate], query: String) -> [AppCandidate] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return candidates }
        return candidates.filter {
            $0.name.searchContains(query) || $0.bundleID.searchContains(query)
        }
    }

    /// `selection` if it is among `visible`, else nil, so "Add" turns off.
    static func selection(_ selection: ID?, among visible: [AppCandidate]) -> ID? {
        guard let selection, visible.contains(where: { $0.id == selection }) else { return nil }
        return selection
    }
}

/// An app found on disk (Sendable, built off the main thread).
struct AppListing: Sendable {
    let bundleID: String
    let name: String
    let path: String

    static let folders = [
        "/Applications", "/Applications/Utilities",
        "/System/Applications", "/System/Applications/Utilities",
    ]

    /// Apps in the standard Applications folders. Folders that cannot be read are
    /// skipped; running apps and the open panel cover the rest.
    static func installed() -> [AppListing] {
        let fm = FileManager.default
        var result: [AppListing] = []
        for folder in folders {
            let names: [String]
            do {
                names = try fm.contentsOfDirectory(atPath: folder)
            } catch {
                if logOnce.firstTime("app-folder-unlisted-\(folder)") {
                    Logger.app.error(
                        "event=app-folder-unlisted folder=\(folder, privacy: .private) \(LoggedError.words(error), privacy: .public)"
                    )
                }
                continue
            }
            for name in names where name.hasSuffix(".app") {
                let url = URL(fileURLWithPath: folder).appendingPathComponent(name)
                guard let id = Bundle(url: url)?.bundleIdentifier else { continue }
                result.append(
                    AppListing(bundleID: id, name: AppDirectory.name(at: url), path: url.path))
            }
        }
        return result
    }
}

/// The system search field in the sheet's header row, focused when the sheet opens as
/// `searchable` does; `searchable` would put it in a toolbar band apart from the title.
struct SheetSearchField: NSViewRepresentable {
    @Binding var text: String
    let prompt: String

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    /// Takes the keyboard focus once it joins the sheet's window.
    final class FocusedSearchField: NSSearchField {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.makeFirstResponder(self)
        }
    }

    func makeNSView(context: Context) -> NSSearchField {
        let field = FocusedSearchField()
        field.placeholderString = prompt
        field.delegate = context.coordinator
        // The cancel (✕) button sends the field's action.
        field.target = context.coordinator
        field.action = #selector(Coordinator.searched(_:))
        field.setAccessibilityLabel(prompt)
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        context.coordinator.text = $text
        if field.stringValue != text { field.stringValue = text }
    }

    @MainActor
    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var text: Binding<String>
        init(text: Binding<String>) { self.text = text }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField else { return }
            text.wrappedValue = field.stringValue
        }

        @objc func searched(_ field: NSSearchField) {
            if text.wrappedValue != field.stringValue { text.wrappedValue = field.stringValue }
        }
    }
}
