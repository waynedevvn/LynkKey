import AppKit
import LynkKeyShared
import SwiftUI
import Testing

@testable import LynkKey

/// The report window's size limits once the hosting controller has laid out its view, in a
/// window that is never shown.
@MainActor
struct ReportWindowSizeTests {
    func laidOutWindow() async throws -> NSWindow {
        let suite = "lynkkey.tests.reportwindowsize"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let model = SettingsModel(store: SettingsStore(defaults: defaults, suiteName: suite))
        let host = NSHostingController(rootView: AnyView(EmptyView()))
        let window = ReportWindowController.makeWindow(host: host)
        host.rootView = AnyView(ReportView(draft: ReportDraft(), close: {}).environment(model))
        window.setContentSize(ReportWindowController.defaultContentSize(on: nil))
        host.view.layoutSubtreeIfNeeded()
        // The hosting controller updates the window's limits on a later turn of the run loop.
        try await Task.sleep(for: .milliseconds(300))
        host.view.layoutSubtreeIfNeeded()
        return window
    }

    @Test func widthStaysFixed() async throws {
        let window = try await laidOutWindow()
        #expect(window.contentMinSize.width == ReportWindow.width)
        #expect(window.contentMaxSize.width == ReportWindow.width)
    }

    @Test func heightKeepsItsMinimum() async throws {
        let window = try await laidOutWindow()
        #expect(window.contentMinSize.height == ReportWindow.minContentHeight)
        #expect(window.contentMaxSize.height > ReportWindow.defaultContentHeight)
    }
}
