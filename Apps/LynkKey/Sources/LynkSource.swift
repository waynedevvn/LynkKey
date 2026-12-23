import AppKit
import Carbon.HIToolbox
import Foundation
import os

/// The input source in use, seen from the app.
@MainActor
enum LynkSource {
    /// Chooses Lynk Key when another keyboard is in use: who opens the app wants to type with it, and
    /// nothing else on the screen would say why it does nothing (D2). Does nothing when it is turned
    /// off in System Settings, which the banner tells.
    ///
    /// - Returns: false when Lynk Key could not be chosen.
    @discardableResult
    static func chooseIfOther() -> Bool {
        guard let app = Bundle.main.bundleIdentifier else { return false }
        let bundle = app + ".inputmethod.LynkKey"
        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
            let id = id(of: current), !id.hasPrefix(bundle)
        else { return true }
        let filter = [kTISPropertyInputSourceID as String: bundle + ".vi"]
        guard
            let vietnamese =
                (TISCreateInputSourceList(filter as CFDictionary, false)?.takeRetainedValue()
                as? [TISInputSource])?.first
        else { return false }
        let status = TISSelectInputSource(vietnamese)
        Logger.app.notice("event=choose-lynk-source status=\(status)")
        return status == noErr
    }

    /// Opens the app again in place of this process.
    ///
    /// An input method put back while this process runs, and turned on by macOS without a question,
    /// stays unknown to it: it can neither choose it nor type with it. A new process can.
    static func reopenApp() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(
            at: Bundle.main.bundleURL, configuration: configuration
        ) { _, error in
            Logger.app.notice("event=reopen-app failed=\(error == nil ? 0 : 1)")
            guard error == nil else { return }
            DispatchQueue.main.async { MainActor.assumeIsolated { NSApp.terminate(nil) } }
        }
    }

    private static func id(of source: TISInputSource) -> String? {
        TISGetInputSourceProperty(source, kTISPropertyInputSourceID).map {
            Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() as String
        }
    }
}
