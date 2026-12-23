import LynkKeyShared
import SwiftUI
import Testing

@testable import LynkKey

// The Settings window's key-path bindings read off the main thread, as SwiftUI's
// asynchronous rendering reads them (`ReleaseChannelRow.body`); a window that is never shown
// renders on the main thread only.

/// `binding`'s value read on a new thread.
func readOffMain<Value: Sendable>(_ binding: Binding<Value>) async -> Value {
    let box = UncheckedBox(binding)
    return await withCheckedContinuation { continuation in
        Thread.detachNewThread { continuation.resume(returning: box.value.wrappedValue) }
    }
}

@MainActor
@Suite("Settings window bindings off the main thread")
struct SettingsBindingTests {
    @Test("the sidebar selection: read off the main thread; nil never clears the page")
    func sidebarSelection() async {
        let state = SettingsWindowState(.apps)
        let binding = SettingsSidebar.selection(state)
        #expect(await readOffMain(binding) == .apps)
        binding.wrappedValue = .updates
        #expect(state.section == .updates)
        binding.wrappedValue = nil
        #expect(state.section == .updates)
    }

    @Test("the uninstall sheet's isPresented: read off the main thread, follows the sheet state")
    func uninstallSheet() async {
        let actions = InputMethodActions(
            installer: FakeInputMethodInstaller(.installed(version: nil)),
            openKeyboardSettings: {}, openInputSources: {},
            shortcut: { .unknown }, englishLayout: { nil })
        let binding = SettingsWindow.uninstallSheetPresented(actions)
        #expect(await readOffMain(binding) == false)
        actions.showUninstallSheetForCapture(true, lynkKeyIsSelected: false)
        #expect(await readOffMain(binding) == true)
        #expect(await readOffMain(SettingsWindow.uninstallSheetPresented(nil)) == false)
    }

    @Test("an app rule's underline popup: read off the main thread, keeps the rule's source")
    func appRuleUnderline() async {
        let suite = "lynkkey.tests.appruleunderline"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = SettingsModel(
            store: SettingsStore(defaults: defaults, suiteName: suite),
            compatibility: .empty)
        let rule = AppRule(bundleID: "com.example.editor", underline: true, source: .suggested)
        model.settings.acceptSuggestion(rule)
        let binding = AppRuleRow.underline(of: rule, in: model)
        #expect(await readOffMain(binding) == true)
        binding.wrappedValue = false
        #expect(
            model.settings.rule(for: rule.bundleID)
                == AppRule(
                    bundleID: "com.example.editor", underline: false, source: .suggested))
        #expect(await readOffMain(binding) == false)
    }

    @Test("the AI switch and tool: read off the main thread; turning it on keeps the tool shown")
    func aiWriting() async {
        let suite = "lynkkey.tests.aiwriting"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = SettingsModel(
            store: SettingsStore(defaults: defaults, suiteName: suite),
            compatibility: .empty)
        @Bindable var bindable = model
        let isOn = $bindable.settings[aiRefineWith: "deepseek"]
        let tool = $bindable.settings[aiToolOr: "deepseek"]
        #expect(await readOffMain(isOn) == false)
        #expect(await readOffMain(tool) == "deepseek")
        #expect(model.settings.aiTool == nil)
        isOn.wrappedValue = true
        #expect(model.settings.aiRefine)
        #expect(model.settings.aiTool == "deepseek")
        tool.wrappedValue = "claude"
        isOn.wrappedValue = false
        isOn.wrappedValue = true
        #expect(await readOffMain(tool) == "claude")
    }
}
