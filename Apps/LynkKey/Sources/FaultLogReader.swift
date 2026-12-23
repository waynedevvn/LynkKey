import Foundation
import OSLog

/// One line of Lynk Key's unified log.
struct FaultLogEntry: Equatable, Sendable {
    enum Level: String, CaseIterable, Sendable {
        case undefined, debug, info, notice, error, fault
    }

    let date: Date
    let level: Level
    let subsystem: String
    let category: String
    let message: String
}

/// What one read of the log found: the line count of every Lynk Key subsystem by level, and the
/// error and fault lines.
struct FaultLogScan: Equatable, Sendable {
    let subsystemPrefix: String
    private(set) var counts: [String: [FaultLogEntry.Level: Int]] = [:]
    private(set) var faults: [FaultLogEntry] = []

    init(subsystemPrefix: String) {
        self.subsystemPrefix = subsystemPrefix
    }

    /// The host app's subsystem is the prefix itself; the input method's sits under it (D24).
    static func isLynkKey(subsystem: String, prefix: String) -> Bool {
        !prefix.isEmpty && (subsystem == prefix || subsystem.hasPrefix(prefix + "."))
    }

    static func isFault(_ level: FaultLogEntry.Level) -> Bool {
        level == .error || level == .fault
    }

    /// Counts `entry` when it is Lynk Key's, and keeps it when it is an error or a fault.
    mutating func add(_ entry: FaultLogEntry) {
        guard Self.isLynkKey(subsystem: entry.subsystem, prefix: subsystemPrefix) else { return }
        counts[entry.subsystem, default: [:]][entry.level, default: 0] += 1
        if Self.isFault(entry.level) { faults.append(entry) }
    }
}

/// Reads Lynk Key's lines, the input method's included, from the unified log on this Mac (D8:
/// read on the Mac, never sent). `OSLogStore.local()` needs an admin account
/// (docs/internal/research/DiagnosticLogging.md section 3).
struct FaultLogReader {
    let subsystemPrefix: String

    /// The host app's bundle ID is the bundle ID prefix (project.yml); nil without one.
    static func standard() -> FaultLogReader? {
        Bundle.main.bundleIdentifier.map(FaultLogReader.init(subsystemPrefix:))
    }

    /// Every Lynk Key line since `date`; throws when the store cannot be opened or read, and
    /// `CancellationError` once `shouldStop` turns true.
    func scan(since date: Date, shouldStop: () -> Bool = { false }) throws -> FaultLogScan {
        let store = try OSLogStore.local()
        // A coarse filter in the store; `FaultLogScan.isLynkKey` decides.
        let predicate = NSPredicate(format: "subsystem BEGINSWITH %@", subsystemPrefix)
        var scan = FaultLogScan(subsystemPrefix: subsystemPrefix)
        for case let log as OSLogEntryLog in try store.getEntries(
            at: store.position(date: date), matching: predicate)
        {
            if shouldStop() { throw CancellationError() }
            scan.add(FaultLogEntry(log))
        }
        return scan
    }

    /// The error and fault lines since `date`.
    func faults(since date: Date, shouldStop: () -> Bool = { false }) throws -> [FaultLogEntry] {
        try scan(since: date, shouldStop: shouldStop).faults
    }
}

extension FaultLogEntry {
    fileprivate init(_ log: OSLogEntryLog) {
        self.init(
            date: log.date, level: Level(log.level), subsystem: log.subsystem,
            category: log.category, message: log.composedMessage)
    }
}

extension FaultLogEntry.Level {
    fileprivate init(_ level: OSLogEntryLog.Level) {
        switch level {
        case .debug: self = .debug
        case .info: self = .info
        case .notice: self = .notice
        case .error: self = .error
        case .fault: self = .fault
        default: self = .undefined
        }
    }
}
