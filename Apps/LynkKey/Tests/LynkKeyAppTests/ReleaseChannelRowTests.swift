import AppKit
import LynkKeyShared
import SwiftUI
import Testing

@testable import LynkKey

/// The row on the page, laid out in a window that is never shown: absent before the
/// first appcast, then the system segmented control with Stable off until a stable
/// release exists (artboard SettingsAbout, `stage`).
@MainActor
@Suite("Release channel row (D7)")
struct ReleaseChannelRowTests {
    func segmentedControls(in view: NSView) -> [NSSegmentedControl] {
        view.subviews.flatMap {
            ($0 as? NSSegmentedControl).map { [$0] } ?? segmentedControls(in: $0)
        }
    }

    /// The Updates & Support page with `channels`; the segmented controls on it and
    /// whether the row reported a frame.
    func layout(_ channels: ReleaseChannels) -> (controls: [NSSegmentedControl], row: Bool) {
        // Only read, so no preferences file is made; a fresh suite never sees an earlier run.
        let suite = "lynkkey.tests.channelrow.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        let model = SettingsModel(store: SettingsStore(defaults: defaults, suiteName: suite))
        var frames: [String: CGRect] = [:]
        let environment = SettingsEnvironment(
            model: model, inputSource: InputSourceStatus(fixed: true), actions: nil,
            layoutProbe: { name, frame in frames[name] = frame.isNull ? nil : frame },
            openWindow: nil,
            updates: UpdatesModel(backend: FakeUpdater(), channels: channels))
        let state = SettingsWindowState(.updates)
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
        let controls = segmentedControls(in: controller.view)
        // Read before taking the page down: its probes then report `.null`.
        let row = frames["releaseChannel"] != nil
        window.contentViewController = nil
        return (controls, row)
    }

    @Test("no row before the first appcast (N5: the stage is unknown)")
    func hiddenBeforeLoad() {
        let result = layout(ReleaseChannels(store: FakeChannelStore()))
        #expect(!result.row && result.controls.isEmpty)
    }

    @Test("no stable release: Beta selected, Stable shown but off")
    func noStable() throws {
        let channels = ReleaseChannels(store: FakeChannelStore())
        channels.appcastLoaded(itemChannels: Feed.betasOnly)
        let result = layout(channels)
        #expect(result.row)
        let control = try #require(result.controls.first)
        #expect(control.segmentCount == 2)
        #expect(control.selectedSegment == 0)
        #expect(control.isEnabled(forSegment: 0) && !control.isEnabled(forSegment: 1))
    }

    @Test("a stable release exists: both on, the user's channel selected")
    func withStable() throws {
        let channels = ReleaseChannels(store: FakeChannelStore())
        channels.appcastLoaded(itemChannels: Feed.withStable)
        let control = try #require(layout(channels).controls.first)
        #expect(control.selectedSegment == 1)
        #expect(control.isEnabled(forSegment: 0) && control.isEnabled(forSegment: 1))
    }

    /// A window that is never shown renders on the main thread only, so the test reads the
    /// binding off the main thread itself (`ReleaseChannelRow.body`).
    @Test("the channel binding can be read off the main thread")
    func bindingOffMain() async {
        let channels = ReleaseChannels(store: FakeChannelStore())
        channels.appcastLoaded(itemChannels: Feed.withStable)
        let binding = ReleaseChannelRow.selection(
            UpdatesModel(backend: FakeUpdater(), channels: channels))
        let read = await withCheckedContinuation {
            (continuation: CheckedContinuation<ReleaseChannel, Never>) in
            let box = UncheckedBox(binding)
            Thread.detachNewThread { continuation.resume(returning: box.value.wrappedValue) }
        }
        #expect(read == .stable)
    }
}
