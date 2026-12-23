import AppKit
import SwiftUI

/// The Settings window, built like System Settings (D9): a fixed sidebar with a search field
/// and the sections, and a grouped `Form` per section.
///
/// SwiftUI has no API to lock the sidebar of a `NavigationSplitView`, so the content is an
/// AppKit split view the app owns (`SettingsSplitViewController`) whose sidebar and pages
/// are SwiftUI views (docs/internal/research/SwiftUIWindowAPI.md, section 1).
struct SettingsWindow: View {
    @State private var state: SettingsWindowState
    @Environment(SettingsModel.self) private var model
    @Environment(InputSourceStatus.self) private var inputSource
    @Environment(\.inputMethodActions) private var actions
    @Environment(\.layoutProbe) private var layoutProbe
    @Environment(\.openWindow) private var openWindow
    @Environment(\.updates) private var updates

    init(initialSection: SettingsSection = .typing) {
        _state = State(initialValue: SettingsWindowState(initialSection))
    }

    var body: some View {
        SettingsSplitView(
            state: state,
            environment: SettingsEnvironment(
                model: model, inputSource: inputSource, actions: actions, layoutProbe: layoutProbe,
                openWindow: openWindow, updates: updates)
        )
        // Under the toolbar to the window's top edge, so the sidebar runs full height.
        .ignoresSafeArea()
        // "Uninstall…" (`InputMethodActions.performUninstall`).
        .sheet(isPresented: Self.uninstallSheetPresented(actions)) {
            if let actions {
                UninstallRemoveSheet(actions: actions)
            }
        }
        // Fixed width, flexible height (`SettingsScene.minSize`).
        .frame(
            minWidth: SettingsScene.minSize.width, maxWidth: SettingsScene.minSize.width,
            minHeight: SettingsScene.minSize.height, maxHeight: .infinity)
    }
}

/// What the sidebar and the page share: the section shown and the sidebar's query, one per
/// window.
@MainActor @Observable
final class SettingsWindowState {
    var section: SettingsSection {
        didSet {
            guard section != oldValue, !isStepping else { return }
            back.append(oldValue)
            forward = []
        }
    }
    /// Pages shown before and after this one, as in System Settings.
    private(set) var back: [SettingsSection] = []
    private(set) var forward: [SettingsSection] = []
    @ObservationIgnored private var isStepping = false
    var query = ""
    /// The sidebar's search field, for Edit › Find
    /// (`SettingsSplitViewController.performFindPanelAction(_:)`).
    @ObservationIgnored weak var searchField: NSSearchField?
    /// The AI of this Mac as a capture shows it; nil looks (`AIServicesView`).
    @ObservationIgnored var thisMac: ThisMacAI?

    init(_ section: SettingsSection) {
        self.section = section
    }

    func goBack() {
        guard let page = back.popLast() else { return }
        forward.append(section)
        step(to: page)
    }

    func goForward() {
        guard let page = forward.popLast() else { return }
        back.append(section)
        step(to: page)
    }

    private func step(to page: SettingsSection) {
        isStepping = true
        section = page
        isStepping = false
    }

    /// The sidebar list's selection; nil is ignored, so the list never clears the page shown.
    var listSelection: SettingsSection? {
        get { section }
        set { if let newValue { section = newValue } }
    }

    var visibleSections: [SettingsSection] {
        SettingsSection.allCases.filter { $0.matches(query) }
    }

    /// Shows the first matching section when the page shown does not match the query; with
    /// no match the page stays.
    func showFirstMatch() {
        let visible = visibleSections
        guard let first = visible.first, !visible.contains(section) else { return }
        section = first
    }
}

/// The scene's environment, handed to the two hosting controllers explicitly: Apple
/// documents no inheritance of the environment into a hosting controller placed inside a
/// representable.
struct SettingsEnvironment: ViewModifier {
    let model: SettingsModel
    let inputSource: InputSourceStatus
    let actions: InputMethodActions?
    let layoutProbe: (@MainActor @Sendable (String, CGRect) -> Void)?
    /// The scene's `openWindow`, passed under `settingsOpenWindow` because the system key is
    /// read-only. Nil in tests, which have no scene.
    let openWindow: OpenWindowAction?
    /// The official build's updater (D7); nil on every other build and in tests.
    var updates: UpdatesModel? = nil

    func body(content: Content) -> some View {
        content
            .environment(model)
            .environment(inputSource)
            .environment(\.inputMethodActions, actions)
            .environment(\.layoutProbe, layoutProbe)
            .environment(\.settingsOpenWindow, openWindow)
            .environment(\.updates, updates)
    }
}

extension EnvironmentValues {
    /// The Settings scene's `openWindow` inside the window's hosting controllers; nil
    /// outside the Settings window, where `openWindow` works.
    @Entry var settingsOpenWindow: OpenWindowAction?
}

/// The split view controller in SwiftUI.
struct SettingsSplitView: NSViewControllerRepresentable {
    let state: SettingsWindowState
    let environment: SettingsEnvironment

    func makeNSViewController(context: Context) -> SettingsSplitViewController {
        SettingsSplitViewController(
            sidebar: SettingsSidebarRoot(state: state, environment: environment),
            detail: SettingsDetailRoot(state: state, environment: environment))
    }

    func updateNSViewController(_ controller: SettingsSplitViewController, context: Context) {
        controller.update(
            sidebar: SettingsSidebarRoot(state: state, environment: environment),
            detail: SettingsDetailRoot(state: state, environment: environment))
    }
}

/// The window's split view: a sidebar the user cannot collapse or resize (D9), and SwiftUI
/// content in `NSHostingController`s.
final class SettingsSplitViewController: NSSplitViewController {
    private let sidebarHost: NSHostingController<SettingsSidebarRoot>
    private let detailHost: NSHostingController<SettingsDetailRoot>
    private let state: SettingsWindowState

    init(sidebar: SettingsSidebarRoot, detail: SettingsDetailRoot) {
        state = sidebar.state
        sidebarHost = NSHostingController(rootView: sidebar)
        detailHost = NSHostingController(rootView: detail)
        super.init(nibName: nil, bundle: nil)

        // `sceneBridgingOptions` is `[]` for a host that is not the window's
        // `contentViewController`. Only the page host fills the toolbar and title (page
        // title, the Apps page's "+" and search field): two hosts filling one toolbar has
        // no documented outcome.
        sidebarHost.sceneBridgingOptions = []
        detailHost.sceneBridgingOptions = [.toolbars, .title]

        let sidebarItem = NSSplitViewItem(sidebarWithViewController: sidebarHost)
        sidebarItem.canCollapse = false
        // After `canCollapse`, which resets this value for sidebars.
        sidebarItem.canCollapseFromWindowResize = false
        sidebarItem.minimumThickness = SettingsScene.sidebarWidth
        sidebarItem.maximumThickness = SettingsScene.sidebarWidth

        addSplitViewItem(sidebarItem)
        addSplitViewItem(NSSplitViewItem(viewController: detailHost))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidAppear() {
        super.viewDidAppear()
        guard let window = view.window else { return }
        NotificationCenter.default.removeObserver(
            self, name: NSWindow.willCloseNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(windowWillClose(_:)),
            name: NSWindow.willCloseNotification, object: window)
    }

    /// Ends editing before SwiftUI takes the toolbar down. Closing with the focus in the Apps
    /// page's toolbar search field crashes otherwise (macOS 27.2): removing the toolbar ends
    /// the field's editing, the input method's deactivation waits for its reply in a nested
    /// run loop, and SwiftUI updates the toolbar again inside its first update.
    @objc private func windowWillClose(_ notification: Notification) {
        (notification.object as? NSWindow)?.makeFirstResponder(nil)
    }

    func update(sidebar: SettingsSidebarRoot, detail: SettingsDetailRoot) {
        sidebarHost.rootView = sidebar
        detailHost.rootView = detail
    }

    /// Gives the sidebar's divider no mouse area, so it cannot be dragged and shows the normal
    /// arrow (D9). The class reference asks overrides of split view delegate methods to call
    /// super.
    override func splitView(
        _ splitView: NSSplitView, effectiveRect proposedEffectiveRect: NSRect,
        forDrawnRect drawnRect: NSRect, ofDividerAt dividerIndex: Int
    ) -> NSRect {
        let rect = super.splitView(
            splitView, effectiveRect: proposedEffectiveRect, forDrawnRect: drawnRect,
            ofDividerAt: dividerIndex)
        return dividerIndex == 0 ? .zero : rect
    }

    /// Keeps AppKit's `toggleSidebar(_:)` off (D9) and enables only Edit › Find › Find…,
    /// while the sidebar has its search field.
    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        if item.action == #selector(NSSplitViewController.toggleSidebar(_:)) { return false }
        if item.action == #selector(performFindPanelAction(_:)) {
            return item.tag == Self.showFindPanelTag && state.searchField != nil
        }
        return super.validateUserInterfaceItem(item)
    }

    /// Menu items ask this when their target implements it: same answers as
    /// `validateUserInterfaceItem(_:)`.
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        validateUserInterfaceItem(menuItem)
    }

    /// Edit › Find › Find… (⌘F) puts the focus in the sidebar's search field (D9).
    ///
    /// SwiftUI does not document which action its Find submenu sends; its binary references
    /// this selector with `NSFindPanelAction.showFindPanel`, not `performTextFinderAction:`
    /// (macOS 27.2). A responder nearer the focus that handles Find itself (the Apps page's
    /// search field) answers first.
    @objc func performFindPanelAction(_ sender: Any?) {
        guard (sender as? NSValidatedUserInterfaceItem)?.tag == Self.showFindPanelTag,
            let field = state.searchField
        else { return }
        field.window?.makeFirstResponder(field)
    }

    private static let showFindPanelTag = Int(NSFindPanelAction.showFindPanel.rawValue)
}

// MARK: - Sidebar

/// The sidebar host's root: the scene's environment around the sidebar.
struct SettingsSidebarRoot: View {
    let state: SettingsWindowState
    let environment: SettingsEnvironment

    var body: some View {
        SettingsSidebar(state: state).modifier(environment)
    }
}

/// The search field, the app with its state as the account in System Settings, then the pages in
/// groups.
struct SettingsSidebar: View {
    @Bindable var state: SettingsWindowState
    @Environment(InputSourceStatus.self) private var inputSource
    /// Focuses the list on appear, so its selected row shows the accent color.
    /// `defaultFocus(_:_:priority:)` does not take inside this hosting controller: the window
    /// opens with no focus and a grey selection.
    @FocusState private var listFocused: Bool

    var body: some View {
        let visible = state.visibleSections
        // A key-path binding (`ReleaseChannelRow.body`).
        List(selection: Self.selection(state)) {
            ForEach(SettingsSection.groups, id: \.self) { group in
                let shown = group.filter(visible.contains)
                if !shown.isEmpty {
                    Section {
                        ForEach(shown) { section in
                            row(section).tag(section)
                        }
                    }
                }
            }
        }
        // A plain hosting controller is no sidebar column to SwiftUI, so ask for the style.
        .listStyle(.sidebar)
        .accessibilityLabel(Text("Settings sections"))
        .focused($listFocused)
        .onAppear { listFocused = true }
        .overlay {
            // No section matches: the system's search empty state; the page stays.
            if visible.isEmpty {
                ContentUnavailableView.search(
                    text: state.query.trimmingCharacters(in: .whitespaces))
            }
        }
        .onChange(of: state.query) {
            state.showFirstMatch()
        }
        // Not `searchable(placement: .sidebar)`: it needs a `NavigationSplitView` sidebar and
        // goes to the toolbar in this hosting controller
        // (docs/internal/research/SwiftUIWindowAPI.md, section 4). Standard inset only (D9).
        .safeAreaInset(edge: .top, spacing: 0) {
            SidebarSearchField(
                text: $state.query, prompt: String(localized: "Search"),
                made: { state.searchField = $0 }
            )
            .controlSize(.large)
            .padding(10)
        }
    }

    @ViewBuilder private func row(_ section: SettingsSection) -> some View {
        if section == .updates {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 36, height: 36)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: "Lynk Key").font(.headline)
                    switch inputSource.isEnabled {
                    case true?: Text("Ready").font(.subheadline).foregroundStyle(.secondary)
                    case false?: Text("Not turned on").font(.subheadline).foregroundStyle(.orange)
                    case nil: EmptyView()
                    }
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        } else {
            Label {
                Text(section.title)
            } icon: {
                SymbolTile(symbol: section.symbol, color: section.tileColor)
            }
        }
    }
}

/// The system `NSSearchField` at the large control size; the query follows every edit and
/// the cancel button.
struct SidebarSearchField: NSViewRepresentable {
    @Binding var text: String
    let prompt: String
    /// Called with the field once made, for Edit › Find.
    var made: (NSSearchField) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        field.controlSize = .large
        field.placeholderString = prompt
        field.setAccessibilityLabel(prompt)
        field.delegate = context.coordinator
        field.target = context.coordinator
        field.action = #selector(Coordinator.searched(_:))
        made(field)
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

// MARK: - Page

/// The page host's root: the shown section with the window's toolbar and title, in the
/// scene's environment.
struct SettingsDetailRoot: View {
    let state: SettingsWindowState
    let environment: SettingsEnvironment

    var body: some View {
        SettingsDetail(section: state.section, thisMac: state.thisMac)
            .environment(\.showSettingsSection) { state.section = $0 }
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    ControlGroup {
                        Button("Back", systemImage: "chevron.left") { state.goBack() }
                            .disabled(state.back.isEmpty)
                        Button("Forward", systemImage: "chevron.right") { state.goForward() }
                            .disabled(state.forward.isEmpty)
                    }
                    .controlGroupStyle(.navigation)
                }
            }
            .modifier(environment)
    }
}

/// One section page, titled with the system's navigation title (D9), which the HIG asks a
/// settings window to take from the visible pane.
struct SettingsDetail: View {
    let section: SettingsSection
    var thisMac: ThisMacAI?

    var body: some View {
        Group {
            switch section {
            case .typing: TypingSettingsView()
            case .smart: SmartSettingsView()
            case .writing: WritingSettingsView()
            case .services: AIServicesView(thisMac: thisMac)
            case .personal: PersonalSettingsView()
            case .apps: AppRulesView()
            case .updates: UpdatesSupportView()
            }
        }
        .navigationTitle(section.title)
    }
}

enum SettingsScene {
    static let id = "settings"
    /// System Settings' window (docs/internal/research/SystemSettingsReference.md).
    static let defaultSize = CGSize(width: 740, height: 560)
    /// System Settings' sidebar column, fixed (`SettingsSplitViewController`).
    static let sidebarWidth: CGFloat = 232
    /// Fixed width, as System Settings' window has (macOS 27.2); `height` is the minimum
    /// under the toolbar.
    static let minSize = CGSize(width: 740, height: 400)
}

extension SettingsWindow {
    /// The uninstall sheet's `isPresented` as a key-path binding (`ReleaseChannelRow.body`);
    /// false without actions.
    static func uninstallSheetPresented(_ actions: InputMethodActions?) -> Binding<Bool> {
        guard let actions else { return .constant(false) }
        @Bindable var bindable = actions
        return $bindable.uninstallSheetPresented
    }
}

extension SettingsSidebar {
    /// The list's selection as a key-path binding (`ReleaseChannelRow.body`).
    static func selection(_ state: SettingsWindowState) -> Binding<SettingsSection?> {
        @Bindable var state = state
        return $state.listSelection
    }
}
