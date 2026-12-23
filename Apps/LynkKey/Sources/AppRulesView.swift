import AppKit
import LynkKeyShared
import SwiftUI

/// "Apps" (mockup "SettingsApps"): the stored app rules (D5), and the suggested apps of the
/// compatibility list, turned on only by the user's click (D13).
struct AppRulesView: View {
    @Environment(SettingsModel.self) private var model
    @State private var query = ""
    @State private var isAdding = false
    @State private var installedSuggestions = AppDirectory.installedSuggestions(in: .empty)
    @State private var selectedRule: String?
    @FocusState private var focusedRule: String?

    /// Installed suggested apps without a stored rule.
    private var suggestions: [AppRule] {
        model.settings.suggestions(
            from: model.compatibility,
            isInstalled: installedSuggestions.contains)
    }

    private func matching(_ rules: [AppRule]) -> [AppRule] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return rules }
        return rules.filter {
            AppDirectory.name(for: $0).searchContains(query) || $0.bundleID.searchContains(query)
        }
    }

    var body: some View {
        let rules = model.settings.appRules
        let visibleRules = matching(rules)
        let visibleSuggestions = matching(suggestions)
        let selected = AppRuleSelection.kept(selectedRule, among: visibleRules)
        let bar = ListEditBar(
            add: { isAdding = true }, remove: selected.map { id in { remove(id) } })
        SettingsPage(search: $query, searchPrompt: Text("Search apps")) {
            Section {
                PaneHeader(.apps, Text("For the few apps where text comes out wrong."))
            }

            Section(header: Text("App rules")) {
                if rules.isEmpty {
                    Text("No app rules yet. Click + to add one.")
                        .layoutProbe("firstRule")
                        .listEditBar(bar)
                } else if visibleRules.isEmpty {
                    Text("No matching apps.")
                        .layoutProbe("firstRule")
                        .listEditBar(bar)
                } else {
                    ForEach(visibleRules) { rule in
                        AppRuleRow(
                            rule: rule, isSelected: rule.bundleID == selected,
                            hasFocus: rule.bundleID == focusedRule
                        )
                        .layoutProbe(
                            rule.id == visibleRules.first?.id
                                ? "firstRule" : "ruleRow-\(rule.bundleID)"
                        )
                        .focusable()
                        .focusEffectDisabled()
                        .focused($focusedRule, equals: rule.bundleID)
                        .onTapGesture { focusedRule = rule.bundleID }
                        .onDeleteCommand { remove(rule.bundleID) }
                        .contextMenu {
                            Button("Remove Rule", role: .destructive) { remove(rule.bundleID) }
                        }
                        .accessibilityActions {
                            Button("Remove Rule") { remove(rule.bundleID) }
                        }
                        .listEditBar(rule.id == visibleRules.last?.id ? bar : nil)
                    }
                }
            }

            if !visibleSuggestions.isEmpty {
                Section {
                    ForEach(visibleSuggestions) { suggestion in
                        SuggestionRow(suggestion: suggestion) {
                            model.settings.acceptSuggestion(suggestion)
                        }
                    }
                } header: {
                    // N5, D13: says when to choose underline, not that it always helps.
                    SectionHeader(
                        title: Text("Suggested"),
                        description: Text(
                            "Text may come out wrong in apps labeled “Suggested” unless underline is on. Choose “Underline” only if an app garbles text as you type."
                        ))
                }
            }
        }
        .onAppear {
            installedSuggestions = AppDirectory.installedSuggestions(in: model.compatibility)
        }
        .onReceive(
            NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
        ) { _ in
            installedSuggestions = AppDirectory.installedSuggestions(in: model.compatibility)
        }
        .onChange(of: focusedRule) { _, focused in
            if let focused { selectedRule = focused }
        }
        .onChange(of: visibleRules.map(\.bundleID)) {
            selectedRule = AppRuleSelection.kept(selectedRule, among: visibleRules)
        }
        .sheet(isPresented: $isAdding) {
            AddAppRuleSheet()
        }
    }

    private func remove(_ bundleID: String) {
        model.settings.removeRule(for: bundleID)
        if selectedRule == bundleID { selectedRule = nil }
        if focusedRule == bundleID { focusedRule = nil }
    }
}

/// The selected rule of the "App rules" list: one at a time, and none once the rule is
/// removed or the search hides it, so "−" never removes a rule the list does not show.
enum AppRuleSelection {
    static func kept(_ selected: String?, among visible: [AppRule]) -> String? {
        guard let selected, visible.contains(where: { $0.bundleID == selected }) else { return nil }
        return selected
    }
}

/// One stored rule with its underline popup (D5); selected by a click, removed with "−",
/// the context menu or the Delete key.
struct AppRuleRow: View {
    @Environment(SettingsModel.self) private var model
    let rule: AppRule
    var isSelected = false
    var hasFocus = false

    var body: some View {
        let name = AppDirectory.name(for: rule)
        LabeledContent {
            Picker(selection: Self.underline(of: rule, in: model)) {
                Text("No Underline").tag(false)
                Text("Underline").tag(true)
            } label: {
                Text("Underline while typing in \(name)")
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
        } label: {
            HStack(spacing: 8) {
                AppIcon(bundleID: rule.bundleID, size: AppIcon.singleLine)
                Text(verbatim: name)
                    .lineLimit(1)
                if rule.source == .suggested {
                    Chip(Text("Suggested"), height: 20, fontSize: 11)
                }
            }
        }
        .modifier(RowSelection(name: name, isSelected: isSelected, hasFocus: hasFocus))
    }
}

/// The selection of an app's row, drawn by the row in the system's selection colors (accent
/// while it has the focus in the active window): a grouped `Form` draws no
/// `listRowBackground` (macOS 27.2), and a `List(selection:)` would put a second scroll view
/// in the page.
struct RowSelection: ViewModifier {
    @Environment(\.controlActiveState) private var activeState
    let name: String
    let isSelected: Bool
    let hasFocus: Bool

    private var emphasized: Bool { isSelected && hasFocus && activeState != .inactive }

    func body(content: Content) -> some View {
        content
            .foregroundStyle(
                emphasized ? Color(nsColor: .alternateSelectedControlTextColor) : .primary
            )
            .environment(\.backgroundProminence, emphasized ? .increased : .standard)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                        .fill(
                            Color(
                                nsColor: emphasized
                                    ? .selectedContentBackgroundColor
                                    : .unemphasizedSelectedContentBackgroundColor)
                        )
                        .padding(Self.outset)
                }
            }
            .contentShape(Rectangle())
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(verbatim: name))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// The fill covers the row's inset but stops 4 pt short of the row's edges on every
    /// side, as the "SettingsAppsSelected" artboard draws it.
    static let outset: CGFloat = 4 - FormRowInset.value
    static let cornerRadius: CGFloat = 7
}

/// "+" and "−" at the bottom of a card that lists apps, as System Settings' lists in a card
/// (Privacy & Security › Accessibility). "−" is off while no row is selected.
struct ListEditBar: View {
    let add: () -> Void
    let remove: (() -> Void)?
    var removeLabel = Text("Remove Rule")

    var body: some View {
        HStack(spacing: 0) {
            glyphButton("plus", label: Text("Add App"), action: add)
                .overlay(alignment: .trailing) {
                    // Drawn over the "+" edge so the "−" keeps its place.
                    Rectangle()
                        .fill(Color(nsColor: .separatorColor))
                        .frame(width: 1, height: Self.dividerHeight)
                        .accessibilityHidden(true)
                }
            glyphButton("minus", label: removeLabel, action: remove ?? {})
                .disabled(remove == nil)
            Spacer(minLength: 0)
        }
        .frame(height: Self.height)
    }

    /// System Settings' bar metrics (docs/internal/research/SystemSettingsReference.md).
    static let height: CGFloat = 24
    static let buttonWidth: CGFloat = 25
    static let dividerHeight: CGFloat = 14

    private func glyphButton(_ symbol: String, label: Text, action: @escaping () -> Void)
        -> some View
    {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12))
                .frame(width: Self.buttonWidth, height: Self.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
        .help(label)
    }
}

/// The grouped `Form`'s row inset on every side (macOS 27.2).
enum FormRowInset {
    static let value: CGFloat = 10
}

extension View {
    /// Puts `bar` under this row, across the card, ending at the card's bottom edge.
    ///
    /// The bar rides inside the last row: a grouped `Form` ignores `listRowInsets` and keeps
    /// rows taller than the bar, so the bar reaches out by the row's inset instead.
    @ViewBuilder
    func listEditBar(_ bar: ListEditBar?) -> some View {
        if let bar {
            VStack(alignment: .leading, spacing: 0) {
                padding(.bottom, FormRowInset.value)
                VStack(spacing: 0) {
                    Divider()
                    bar
                }
                .padding(.horizontal, -FormRowInset.value)
                .layoutProbe("ruleBar")
            }
            .padding(.bottom, -FormRowInset.value)
        } else {
            self
        }
    }
}

extension AppRuleRow {
    /// The popup's selection as a key-path binding (`ReleaseChannelRow.body`). The stored
    /// rule keeps its place and source whatever the choice (D13).
    static func underline(of rule: AppRule, in model: SettingsModel) -> Binding<Bool> {
        @Bindable var model = model
        return $model.settings[underline: rule.bundleID, fallback: rule.underline]
    }
}

/// One suggestion with "Turn On Underline", which stores the rule. The list's per-app notes
/// are for maintainers and are not shown (N5).
struct SuggestionRow: View {
    let suggestion: AppRule
    let accept: () -> Void

    var body: some View {
        let name = AppDirectory.name(for: suggestion)
        LabeledContent {
            Button("Turn On Underline", action: accept)
                .accessibilityLabel(Text("Turn on underline for \(name)"))
        } label: {
            HStack(spacing: 8) {
                AppIcon(bundleID: suggestion.bundleID, size: AppIcon.twoLine)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: name)
                        .lineLimit(1)
                    Subtitle(Text("Text may come out wrong without underline"))
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: name))
    }
}

/// An app's icon, hidden from VoiceOver since the row reads the name. Sizes as System
/// Settings' app rows, one-line and with a secondary line
/// (docs/internal/research/SystemSettingsReference.md, "Icon ứng dụng trong hàng").
struct AppIcon: View {
    static let singleLine: CGFloat = 24
    static let twoLine: CGFloat = 32

    let bundleID: String
    let size: CGFloat

    var body: some View {
        Image(nsImage: AppDirectory.icon(for: bundleID))
            .resizable()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Names and icons of installed apps, through Launch Services.
@MainActor
enum AppDirectory {
    static func url(for bundleID: String) -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
    }

    nonisolated static func name(at url: URL) -> String {
        FileManager.default.displayName(atPath: url.path)
            .replacingOccurrences(of: ".app", with: "", options: [.anchored, .backwards])
    }

    /// The installed app's name, else the rule's, else the bundle ID.
    static func name(for rule: AppRule) -> String {
        name(for: rule.bundleID, else: rule.displayName)
    }

    static func name(for bundleID: String, else name: String? = nil) -> String {
        if let url = url(for: bundleID) { return self.name(at: url) }
        return name ?? bundleID
    }

    /// The suggested bundle IDs of `list` that are installed on this Mac.
    static func installedSuggestions(in list: CompatibilityList) -> Set<String> {
        Set(list.suggestedBundleIDs.filter { url(for: $0) != nil })
    }

    static func icon(for bundleID: String) -> NSImage {
        if let url = url(for: bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSWorkspace.shared.icon(for: .application)
    }
}
