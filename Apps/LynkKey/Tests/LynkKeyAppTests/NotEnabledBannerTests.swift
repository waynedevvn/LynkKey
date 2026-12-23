import AppKit
import LynkKeyShared
import SwiftUI
import Testing

@testable import LynkKey

/// `NotEnabledBanner` in each state, through the real window laid out in a window that
/// is never shown; the pages' `layoutProbe`s report where each view is.
@MainActor
@Suite("Not-enabled banner")
struct NotEnabledBannerTests {
    /// Frames the pages report, by probe name; a view that is gone takes its frame out.
    final class Probes {
        var frames: [String: CGRect] = [:]
    }

    /// Lays out `tab` of the window and returns the frames its probes report.
    func layout(_ tab: MainWindow.Tab, enabled: Bool?, actions: InputMethodActions? = nil)
        -> [String: CGRect]
    {
        let suite = "lynkkey.tests.banner"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let model = SettingsModel(store: SettingsStore(defaults: defaults, suiteName: suite))
        let probes = Probes()
        // Drawing the real icon waits for the icon service of macOS, which never answers on the
        // virtual Macs of GitHub Actions.
        NSApplication.shared.applicationIconImage = NSImage(size: NSSize(width: 56, height: 56))
        let host = NSHostingController(
            rootView: MainWindow(tab: tab)
                .environment(model)
                .environment(InputSourceStatus(fixed: enabled))
                .environment(\.inputMethodActions, actions)
                .environment(\.layoutProbe) { name, frame in
                    probes.frames[name] = frame.isNull ? nil : frame
                })
        let window = NSWindow(
            contentRect: CGRect(origin: .zero, size: SettingsScene.defaultSize),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentViewController = host
        for _ in 0..<20 {
            RunLoop.main.run(until: Date().addingTimeInterval(0.03))
            host.view.layoutSubtreeIfNeeded()
        }
        let frames = probes.frames
        window.contentViewController = nil
        return frames
    }

    /// The banner probe `banner` is above every other view the page reports; at least one
    /// other view must report, or the order says nothing.
    func expectBannerFirst(
        _ frames: [String: CGRect], _ banner: String, on section: MainWindow.Tab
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
        arguments: MainWindow.Tab.allCases)
    func firstOnEveryPage(_ section: MainWindow.Tab) {
        expectBannerFirst(layout(section, enabled: false), "banner.idle", on: section)
    }

    @Test(
        "enabled, or a state that cannot be read (N5): no banner",
        arguments: [true, nil] as [Bool?])
    func hidden(_ enabled: Bool?) {
        for section in MainWindow.Tab.allCases {
            let frames = layout(section, enabled: enabled)
            #expect(
                frames.keys.filter { $0.hasPrefix("banner") }.isEmpty,
                "\(section), enabled \(String(describing: enabled))")
            #expect(frames["firstRow"] != nil, "\(section): the page laid out nothing")
        }
    }

    func actions(_ installer: FakeInputMethodInstaller) -> InputMethodActions {
        InputMethodActions(
            installer: installer, openKeyboardSettings: {},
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
            layout(.home, enabled: false, actions: actions), "banner.working", on: .home)
        installer.release = .notEnabled
        _ = await run.value
    }

    @Test("after Turn On Again: macOS kept Lynk off, then still first")
    func keptOff() async {
        let installer = FakeInputMethodInstaller(.installed(version: nil))
        installer.enableOutcome = .notEnabled
        let actions = actions(installer)
        _ = await actions.enableFromBanner()
        #expect(actions.banner == .notEnabled)
        for section in MainWindow.Tab.allCases {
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
            layout(.home, enabled: true, actions: actions), "banner.enabled", on: .home)
        actions.dismissBanner()
        #expect(
            layout(.home, enabled: true, actions: actions).keys.filter { $0.hasPrefix("banner") }
                .isEmpty)
    }
}
