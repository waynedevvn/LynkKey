import Foundation

@testable import LynkKeyInputMethodCore

/// The value of ` name=` in `line`, nil when absent.
func field(_ name: String, in line: String) -> String? {
    line.split(separator: " ").first { $0.hasPrefix(name + "=") }.map {
        String($0.dropFirst(name.count + 1))
    }
}

func trace(_ kind: PerfLog.Kind, startNs: UInt64, inPlace: KeyTrace.InPlace? = nil) -> KeyTrace {
    KeyTrace(
        kind: kind, app: "com.example.app", startNs: startNs, eventNs: 7,
        handleEndNs: startNs + 500,
        calls: ClientCallTimeline(), inPlace: inPlace)
}

/// Runs `bodies` on threads of their own and waits for all of them.
func runConcurrently(_ bodies: [@Sendable () -> Void]) {
    let group = DispatchGroup()
    for body in bodies {
        group.enter()
        Thread.detachNewThread {
            body()
            group.leave()
        }
    }
    group.wait()
}
