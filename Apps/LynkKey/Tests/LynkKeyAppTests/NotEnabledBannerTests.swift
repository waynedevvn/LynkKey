import AppKit
import LynkKeyShared
import SwiftUI
import Testing

@testable import LynkKey

/// `NotEnabledBanner` in each state, through the real split view laid out in a window that
/// is never shown; the pages' `layoutProbe`s report where each view is.
@MainActor
@Suite("Not-enabled banner")
struct NotEnabledBannerTests {
    /// Frames the pages report, by probe name; a view that is gone takes its frame out.
    final class Probes {
        var frames: [String: CGRect] = [:]
    }

    /// Lays out `section` of the Settings window and returns the frames its probes report.
    func layout(_ section: SettingsSection, enabled: Bool?, actions: InputMethodActions? = nil)
        -> [String: CGRect]
    {
        let suite = "lynkkey.tests.banner"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let model = SettingsModel(store: SettingsStore(defaults: defaults, suiteName: suite))
        let probes = Probes()
        let environment = SettingsEnvironment(
            model: model, inputSource: InputSourceStatus(fixed: enabled), actions: actions,
            layoutProbe: { name, frame in probes.frames[name] = frame.isNull ? nil : frame },
            openWindow: nil)
        let state = SettingsWindowState(section)
        let controller = SettingsSplitViewController(
            sidebar: SettingsSidebarRoot(state: state, environment: environment),
            detail: SettingsDetailRoot(state: state, environment: environment))
        let window = NSWindow(
            contentRect: CGRect(origin: .zero, size: SettingsScene.defaultSize),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentViewController = controller
        for _ in 0..<20 {
            RunLoop.main.run(until: Date().addingTimeInterval(0.03))
            controller.view.layoutSubtreeIfNeeded()
        }
        let frames = probes.frames
        window.contentViewController = nil
        return frames
    }

    /// The banner probe `banner` is above every other view the page reports; at least one
    /// other view must report, or the order says nothing.
    func expectBannerFirst(
        _ frames: [String: CGRect], _ banner: String, on section: SettingsSection
    ) {
        let banners = frames.keys.filter { $0.hasPrefix("banner") }
        #expect(banners == [banner], "\(section): banner probes \(banners.sorted())")
        guard let top = frames[banner] else { return }
        let page = frames.filter { !$0.key.hasPrefix("banner") }
        #expect(!page.isEmpty, "\(section): no view of the page reported a frame")
        for (name, frame) in page {
            #expect(
                frame.minY >= top.maxY,
                "\(section): \(name) at y \(frame.minY), above the banner's bottom \(top.maxY)")
        }
    }

    @Test(
        "not enabled: the banner is the first card of every page",
        arguments: SettingsSection.allCases)
    func firstOnEveryPage(_ section: SettingsSection) {
        expectBannerFirst(layout(section, enabled: false), "banner.idle", on: section)
    }

    @Test(
        "enabled, or a state that cannot be read (N5): no banner",
        arguments: [true, nil] as [Bool?])
    func hidden(_ enabled: Bool?) {
        for section in SettingsSection.allCases {
            let frames = layout(section, enabled: enabled)
            #expect(
                frames.keys.filter { $0.hasPrefix("banner") }.isEmpty,
                "\(section), enabled \(String(describing: enabled))")
            #expect(frames["firstRow"] != nil, "\(section): the page laid out nothing")
        }
    }

    func actions(_ installer: FakeInputMethodInstaller) -> InputMethodActions {
        InputMethodActions(
            installer: installer, openKeyboardSettings: {}, openInputSources: {},
            shortcut: { .unknown }, englishLayout: { nil })
    }

    @Test("after Turn On Again: waiting for Allow, then still first")
    func waiting() async {
        let installer = FakeInputMethodInstaller(.installed(version: nil))
        installer.enableWaits = true
        let actions = actions(installer)
        let run = Task { await actions.enableFromBanner() }
        for _ in 0..<200 where !installer.enableWaiting {
            try? await Task.sleep(for: .milliseconds(5))
        }
        #expect(actions.banner == .working)
        expectBannerFirst(
            layout(.typing, enabled: false, actions: actions), "banner.working", on: .typing)
        installer.release = .notEnabled
        _ = await run.value
    }

    @Test("after Turn On Again: macOS kept Lynk Key off, then still first")
    func keptOff() async {
        let installer = FakeInputMethodInstaller(.installed(version: nil))
        installer.enableOutcome = .notEnabled
        let actions = actions(installer)
        _ = await actions.enableFromBanner()
        #expect(actions.banner == .notEnabled)
        for section in SettingsSection.allCases {
            expectBannerFirst(
                layout(section, enabled: false, actions: actions), "banner.notEnabled", on: section)
        }
    }

    @Test("after Turn On Again: enabled, the confirmation first until Hide")
    func enabled() async {
        let installer = FakeInputMethodInstaller(.installed(version: nil))
        let actions = actions(installer)
        _ = await actions.enableFromBanner()
        #expect(actions.banner == .enabled)
        // The status has caught up (Lynk Key is on); the confirmation stays until "Hide".
        expectBannerFirst(
            layout(.typing, enabled: true, actions: actions), "banner.enabled", on: .typing)
        actions.dismissBanner()
        #expect(
            layout(.typing, enabled: true, actions: actions).keys.filter { $0.hasPrefix("banner") }
                .isEmpty)
    }
}
