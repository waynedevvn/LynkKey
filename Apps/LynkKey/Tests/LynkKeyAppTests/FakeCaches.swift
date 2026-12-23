import Foundation
import Testing

@testable import LynkKey

/// The per-app input source caches (D37): what the passes return, and what they were asked.
@MainActor
final class FakeCaches: InputSourceCaches {
    var cleared = InputSourceCacheCounts(removed: 4)
    /// What the verification pass finds (default: every cache lists Lynk Key).
    var checked = InputSourceCacheCounts(checked: 3)
    var markers: [String] = []
    var log: [String] = []
    var order: Order?

    func clearAll() -> InputSourceCacheCounts {
        log.append("clearCaches")
        order?.log.append("clearCaches")
        return cleared
    }
    func removeCaches(notMentioning marker: String) -> InputSourceCacheCounts {
        log.append("checkCaches")
        order?.log.append("checkCaches")
        markers.append(marker)
        return checked
    }
}
