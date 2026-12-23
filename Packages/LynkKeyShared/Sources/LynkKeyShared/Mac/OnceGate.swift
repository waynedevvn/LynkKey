import os

/// Lets each fault of Lynk Key through to the log once per process.
///
/// A fault that can recur on every key or activation would otherwise log when the user
/// typed, which Release builds must not record (D8). One line per process still shows that
/// the fault happened in the build the user runs.
public final class OnceGate<Fault: Hashable & Sendable>: Sendable {
    private let passed = OSAllocatedUnfairLock<Set<Fault>>(initialState: [])

    public init() {}

    /// True the first time `fault` is given, false after that, from any thread.
    public func firstTime(_ fault: Fault) -> Bool {
        passed.withLock { $0.insert(fault).inserted }
    }
}
