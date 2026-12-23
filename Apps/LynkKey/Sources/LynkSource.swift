import Carbon.HIToolbox
import Foundation
import os

/// The input source in use, seen from the app.
@MainActor
enum LynkSource {
    /// Chooses Lynk Key when another keyboard is in use: who opens the app wants to type with it, and
    /// nothing else on the screen would say why it does nothing (D2). Does nothing when it is turned
    /// off in System Settings, which the banner tells.
    static func chooseIfOther() {
        guard let app = Bundle.main.bundleIdentifier else { return }
        let bundle = app + ".inputmethod.LynkKey"
        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
            let id = id(of: current), !id.hasPrefix(bundle)
        else { return }
        let filter = [kTISPropertyInputSourceID as String: bundle + ".vi"]
        guard
            let vietnamese =
                (TISCreateInputSourceList(filter as CFDictionary, false)?.takeRetainedValue()
                as? [TISInputSource])?.first
        else { return }
        let status = TISSelectInputSource(vietnamese)
        Logger.app.notice("event=choose-lynk-source status=\(status)")
    }

    private static func id(of source: TISInputSource) -> String? {
        TISGetInputSourceProperty(source, kTISPropertyInputSourceID).map {
            Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() as String
        }
    }
}
