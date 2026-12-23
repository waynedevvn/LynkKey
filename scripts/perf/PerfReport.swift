// Per-app timing of a Debug Lynk Key from its `perf` log lines: the body of scripts/perf/perf-report.sh,
// which documents every row; checked by scripts/tests/perf-report-tests.sh.
//
// Usage: perf-report [--app FILTER] [--pool] < LOG
//   FILTER  keeps the apps whose bundle ID contains it, any ASCII case.
//   --pool  puts every app's times in one group named "all"; gaps stay per app.
//
// Prints, per group in byte order, a blank line, the group's name, then one row per metric in
// byte order: a sum for counts, `n= p50= p99= max=` (nearest rank) otherwise. Prints nothing when
// the log has no measurement. Exit status 2: wrong arguments.
import Foundation

/// One log line, split into blank-separated words. Reads UTF-8 bytes rather than Characters:
/// the log's names and values are ASCII, and comparing Characters is about eight times slower.
struct LogLine {
    private let bytes: [UInt8]
    private let words: [ArraySlice<UInt8>]

    init(_ text: String) {
        bytes = Array(text.utf8)
        words = bytes.split(whereSeparator: { $0 == UInt8(ascii: " ") || $0 == UInt8(ascii: "\t") })
    }

    func contains(_ text: String) -> Bool {
        let needle = Array(text.utf8)
        guard let first = needle.first, needle.count <= bytes.count else { return false }
        return (0...(bytes.count - needle.count)).contains { start in
            bytes[start] == first && bytes[start..<(start + needle.count)].elementsEqual(needle)
        }
    }

    /// The value of the first `name=` word, "" when no word has it.
    subscript(name: String) -> String {
        let prefix = Array((name + "=").utf8)
        guard let word = words.first(where: { $0.starts(with: prefix) }) else { return "" }
        return String(decoding: word.dropFirst(prefix.count), as: UTF8.self)
    }
}

/// A logged number: its longest numeric prefix, 0 when it has none.
func number(_ text: String) -> Double { strtod(text, nil) }

/// A logged duration that is there and not negative; a negative one means "not measured".
func measured(_ text: String) -> Double? {
    guard !text.isEmpty else { return nil }
    let value = number(text)
    return value >= 0 ? value : nil
}

/// The bucket of a gap between two keys, in ms.
func gapBucket(_ ms: Double) -> String {
    switch ms {
    case ..<2: "a_lt2ms"
    case ..<10: "b_2to10ms"
    case ..<20: "c_10to20ms"
    default: "d_ge20ms"
    }
}

let gapBuckets = ["a_lt2ms", "b_2to10ms", "c_10to20ms", "d_ge20ms"]

/// Metrics printed as a sum rather than as percentiles.
func isCount(_ metric: String) -> Bool {
    let prefixes = [
        "count_", "event_", "typed_read_", "diff_", "gap_", "evgap_", "drain_count",
        "drain_trigger_", "drain_contended_delta_sum", "handle_tail_count",
    ]
    return prefixes.contains(where: metric.hasPrefix) || metric == "bksp_applied"
        || metric == "bksp_timeout"
}

struct PerfReport {
    let filter: String
    let pool: Bool
    private(set) var samples: [String: [String: [Double]]] = [:]
    private var lastKeyNs: [String: Double] = [:]
    private var lastEventNs: [String: Double] = [:]
    private var timedGroups: Set<String> = []

    init(filter: String, pool: Bool) {
        self.filter = filter.asciiLowercased()
        self.pool = pool
    }

    mutating func read(_ line: LogLine) {
        if line.contains(" key kind="), !readKey(line) { return }
        if line.contains(" drain trigger=") { readDrain(line) }
        if line.contains(" handle_tail key_seq=") { add("diagnostics", "handle_tail_count", 1) }
        if line.contains(" event name=") { readEvent(line) }
    }

    /// Every gap bucket of every app with arrival times, zero included, so readers of the report
    /// (scripts/selftest/load/run.sh) always find them.
    mutating func finish() {
        for group in timedGroups {
            for bucket in gapBuckets {
                add(group, "gap_" + bucket, 0)
                add(group, "evgap_" + bucket, 0)
            }
            for bad in ["mismatch", "resync"] {
                add(group, "gap_lt10_" + bad, 0)
                add(group, "gap_ge10_" + bad, 0)
            }
        }
    }

    private func matches(_ app: String) -> Bool {
        filter.isEmpty || app.asciiLowercased().contains(filter)
    }

    private mutating func add(_ group: String, _ metric: String, _ value: Double) {
        samples[group, default: [:]][metric, default: []].append(value)
    }

    /// Reads a key line; false when the line is not one of the apps asked for, and so is read no further.
    private mutating func readKey(_ line: LogLine) -> Bool {
        let source = line["app"]
        let kind = line["kind"]
        guard !source.isEmpty, !kind.isEmpty, matches(source) else { return false }
        let group = pool ? "all" : source

        let typedRead = line["typed_read"]
        let diff = line["diff"]
        if !typedRead.isEmpty, typedRead != "none" {
            add(group, "typed_read_\(typedRead)_seeded\(line["seeded"])", 1)
        }
        if diff == "0" || diff == "1" { add(group, "diff_" + diff, 1) }
        add(group, "count_" + kind, 1)

        let handle = line["handle_ns"]
        // N3 "Ngoại lệ sau ⌫ chưa áp": the wait, and the time of the key without it (D42).
        let bksp = line["bksp"]
        let waitNs = measured(line["bksp_wait_ns"])
        if !bksp.isEmpty {
            add(group, "bksp_" + bksp, 1)
            add(group, "bksp_asks", number(line["bksp_asks"]))
        }
        if let waitNs { add(group, "bksp_wait_us", waitNs / 1000) }
        if !handle.isEmpty {
            let handleNs = number(handle)
            add(group, "handle_us", handleNs / 1000)
            add(group, "handle_nowait_us", (handleNs - (waitNs ?? 0)) / 1000)
            if ["replace", "mismatch", "unsupported"].contains(kind) {
                add(group, "handle_replace_us", handleNs / 1000)
            }
            if kind.hasPrefix("seed") { add(group, "handle_seed_us", handleNs / 1000) }
        }
        if let ns = measured(line["sel_ns"]) { add(group, "selectedRange_us", ns / 1000) }
        if let ns = measured(line["ins_ns"]) { add(group, "insertText_us", ns / 1000) }
        // D20 "Thêm dấu cho từ đã gõ": attributedSubstring.
        if let ns = measured(line["read_ns"]) { add(group, "attributedSubstring_us", ns / 1000) }
        readArrival(line, source: source, group: group, kind: kind)
        return true
    }

    /// Gaps between keys of the same app, and the lag of each key behind its event; a gap over
    /// 1 s is another run or a pause in typing and is skipped.
    private mutating func readArrival(_ line: LogLine, source: String, group: String, kind: String)
    {
        let keyText = line["t_ns"]
        guard !keyText.isEmpty else { return }
        timedGroups.insert(group)
        let keyNs = number(keyText)
        if let last = lastKeyNs[source] {
            let gapMs = (keyNs - last) / 1e6
            if gapMs >= 0, gapMs <= 1000 {
                add(group, "gap_" + gapBucket(gapMs), 1)
                let bad = kind == "mismatch" ? "mismatch" : kind.hasPrefix("resync") ? "resync" : ""
                if !bad.isEmpty { add(group, (gapMs < 10 ? "gap_lt10_" : "gap_ge10_") + bad, 1) }
            }
        }
        lastKeyNs[source] = keyNs

        let eventText = line["ev_ns"]
        let eventNs = number(eventText)
        guard !eventText.isEmpty, eventNs > 0 else { return }
        let lagUs = (keyNs - eventNs) / 1000
        if lagUs >= 0 { add(group, "lag_us", lagUs) }
        if let last = lastEventNs[source] {
            let gapMs = (eventNs - last) / 1e6
            if gapMs >= 0, gapMs <= 1000 { add(group, "evgap_" + gapBucket(gapMs), 1) }
        }
        lastEventNs[source] = eventNs
    }

    /// The diagnostics log itself (DiagnosticLog), for the whole process whatever FILTER says.
    private mutating func readDrain(_ line: LogLine) {
        add("diagnostics", "drain_count", 1)
        add("diagnostics", "drain_trigger_" + line["trigger"], 1)
        add("diagnostics", "drain_batch", number(line["batch"]))
        add("diagnostics", "drain_us", number(line["drain_ns"]) / 1000)
        add("diagnostics", "drain_contended_delta_sum", number(line["contended_delta"]))
    }

    private mutating func readEvent(_ line: LogLine) {
        var app = line["app"]
        let name = line["name"]
        guard matches(app) else { return }
        if pool, !app.isEmpty { app = "all" }
        if !app.isEmpty, !name.isEmpty { add(app, "event_" + name, 1) }
    }

    func printed() -> String {
        var out = ""
        for group in samples.keys.sorted(by: byteOrder) {
            out += "\n\(group)\n"
            let metrics = samples[group]!
            for metric in metrics.keys.sorted(by: byteOrder) {
                out += row(metric, metrics[metric]!.sorted()) + "\n"
            }
        }
        return out
    }

    private func row(_ metric: String, _ values: [Double]) -> String {
        let name =
            "  " + metric.padding(toLength: max(22, metric.count), withPad: " ", startingAt: 0)
        if isCount(metric) {
            let sum = values.reduce(0, +)
            return name + String(format: " %8lld", sum.isFinite ? Int64(sum) : 0)
        }
        let n = values.count
        let p50 = values[max((50 * n + 99) / 100, 1) - 1]
        let p99 = values[max((99 * n + 99) / 100, 1) - 1]
        return name
            + String(
                format: " n=%-7ld p50=%-10.1f p99=%-10.1f max=%.1f", n, p50, p99, values[n - 1])
    }
}

func byteOrder(_ a: String, _ b: String) -> Bool { a.utf8.lexicographicallyPrecedes(b.utf8) }

extension String {
    func asciiLowercased() -> String {
        String(decoding: utf8.map { (65...90).contains($0) ? $0 + 32 : $0 }, as: UTF8.self)
    }
}

var filter = ""
var pool = false
var arguments = CommandLine.arguments.dropFirst()
while let argument = arguments.popFirst() {
    switch argument {
    case "--app":
        guard let value = arguments.popFirst() else {
            fputs("perf-report: --app needs a value\n", stderr)
            exit(2)
        }
        filter = value
    case "--pool": pool = true
    default:
        fputs("perf-report: unknown argument \(argument)\n", stderr)
        exit(2)
    }
}

var report = PerfReport(filter: filter, pool: pool)
while let line = readLine(strippingNewline: true) { report.read(LogLine(line)) }
report.finish()
print(report.printed(), terminator: "")
