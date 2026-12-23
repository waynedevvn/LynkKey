// Cuts one cell's lines out of a Debug Lynk Key's diagnostics log (DiagnosticLog), by record
// sequence number rather than by time: `log show --start` takes whole seconds, so a window can
// hold the lines of the cell before. Called by typing/run.sh (save_cell_evidence) and checked by
// scripts/tests/cell-log-tests.sh.
//
// Usage: cell-log drained SINCE < LOG
//        cell-log cut START_POST TYPED_FROM END_POST STATUS_FILE < LOG > CELL_LOG
//   Times are CLOCK_UPTIME_RAW ns, as uptime-ns prints them.
//
// Input: `log show --style compact` lines of the input method's subsystem. Every record line
// (key, replace, event, modifiers, handle_tail) carries ` seq=`, numbered per process; key and replace lines
// of one key share it. A `drain trigger=` line closes each drain, with the process's counters:
// `created` (records numbered so far, kept or dropped), `dropped`, `pending` (not yet written).
// DiagnosticFormat.summaryLine writes that line.
//
// The cell is bounded by two drains the script asks for with `notifyutil -p`, found by `at_ns`
// (when the drain began):
//   start drain  the first `trigger=request` drain begun at or after START_POST and done
//                (at_ns + drain_ns) before TYPED_FROM, that is, before the first key of the cell;
//   end drain    the first `trigger=request` drain begun at or after END_POST, asked for after
//                the last key.
// The cell's records are the end drain's process's records with start.created < seq <=
// end.created. With no start drain, a log the process started during the cell (its drain 1 begun
// at or after START_POST) bounds it at seq 0; anything else has no lower bound.
//
// drained  exit 0 when a request drain begun at or after SINCE is in the log, 1 otherwise.
// cut      prints the cell's lines (records once each, then the drains after the start drain up
//          to the end drain) and writes one line to STATUS_FILE:
//            ok records=N drains=K duplicates=D
//            dropped records=N dropped=D drains=K duplicates=D   (the ring dropped D records)
//            none <reason>                                       (prints no line)
//          A drain line, or a record's seq, of the cell's process that does not parse makes the
//          cell `none`.
// Exit status 2: wrong arguments, or STATUS_FILE cannot be written.
import Darwin

struct Drain {
    let pid: String
    let trigger: String
    let index: Int
    let beganNs: Int
    let doneNs: Int
    let created: Int
    let dropped: Int
    let pending: Int
    let line: String

    init?(pid: String, message: String, line: String) {
        guard let trigger = field(message, "trigger"), !trigger.isEmpty,
            let index = intField(message, "drain_index"), let beganNs = intField(message, "at_ns"),
            let drainNs = intField(message, "drain_ns"), let created = intField(message, "created"),
            let dropped = intField(message, "dropped"), let pending = intField(message, "pending")
        else { return nil }
        self.pid = pid
        self.trigger = trigger
        self.index = index
        self.beganNs = beganNs
        doneNs = beganNs + drainNs
        self.created = created
        self.dropped = dropped
        self.pending = pending
        self.line = line
    }
}

struct Record {
    let pid: String
    let seq: Int
    let line: String
}

/// Key and replace lines of one key share a seq, so a line repeats only with its kind.
struct RecordKey: Hashable {
    let pid: String
    let kind: String
    let seq: Int
}

/// The value of ` name=` in a message: up to the next space, nil when the field is absent.
func field(_ message: String, _ name: String) -> String? {
    let prefix = name + "="
    for token in message.split(separator: " ", omittingEmptySubsequences: false)
    where token.hasPrefix(prefix) {
        return String(token.dropFirst(prefix.count))
    }
    return nil
}

func intField(_ message: String, _ name: String) -> Int? {
    field(message, name).flatMap { Int($0) }
}

/// Where the message starts in a compact line: after `] [subsystem:category] `.
func messageStart(_ bytes: [UInt8]) -> Int? {
    let close = UInt8(ascii: "]")
    let space = UInt8(ascii: " ")
    let open = UInt8(ascii: "[")
    var i = 0
    while i + 2 < bytes.count {
        if bytes[i] == close, bytes[i + 1] == space, bytes[i + 2] == open {
            var j = i + 3
            while j < bytes.count, bytes[j] != close { j += 1 }
            if j + 1 < bytes.count, bytes[j + 1] == space { return j + 2 }
        }
        i += 1
    }
    return nil
}

/// The pid in the process column, `LynkKeyInputMethod[pid:tid]`.
func processID(_ line: String) -> String? {
    let columns = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
    guard columns.count >= 4 else { return nil }
    let column = Array(columns[3].utf8)
    let digits = UInt8(ascii: "0")...UInt8(ascii: "9")
    for i in column.indices where column[i] == UInt8(ascii: "[") {
        var j = i + 1
        while j < column.count, digits.contains(column[j]) { j += 1 }
        if j > i + 1, j < column.count, column[j] == UInt8(ascii: ":") {
            return String(decoding: column[(i + 1)..<j], as: UTF8.self)
        }
    }
    return nil
}

struct DiagnosticsWindow {
    var drains: [Drain] = []
    var records: [Record] = []
    var duplicates: Set<RecordKey> = []
    var malformed: [(pid: String, line: String)] = []
    private var seen: Set<RecordKey> = []

    mutating func read(_ line: String) {
        let bytes = Array(line.utf8)
        guard let start = messageStart(bytes), let pid = processID(line) else { return }
        let message = String(decoding: bytes[start...], as: UTF8.self)
        if message.hasPrefix("drain trigger=") {
            if let drain = Drain(pid: pid, message: message, line: line) {
                drains.append(drain)
            } else {
                malformed.append((pid, line))
            }
            return
        }
        guard let seqText = field(message, "seq") else { return }
        guard let seq = Int(seqText) else {
            malformed.append((pid, line))
            return
        }
        let key = RecordKey(pid: pid, kind: String(message.prefix { $0 != " " }), seq: seq)
        guard seen.insert(key).inserted else {
            duplicates.insert(key)
            return
        }
        records.append(Record(pid: pid, seq: seq, line: line))
    }

    func firstRequest(since: Int, doneBefore: Int? = nil, pid: String? = nil) -> Drain? {
        drains.first { drain in
            drain.trigger == "request" && drain.beganNs >= since
                && doneBefore.map { drain.doneNs < $0 } ?? true
                && pid.map { drain.pid == $0 } ?? true
        }
    }

    func cut(startPost: Int, typedFrom: Int, endPost: Int) -> (lines: [String], verdict: String) {
        func none(_ reason: String) -> (lines: [String], verdict: String) { ([], "none " + reason) }

        guard let end = firstRequest(since: endPost) else {
            return none("không thấy dòng drain trigger=request sau yêu cầu xả cuối ô")
        }
        let pid = end.pid
        let badLines = malformed.filter { $0.pid == pid }
        if let first = badLines.first {
            return none("nhật ký có \(badLines.count) dòng sai dạng, dòng đầu: \(first.line)")
        }
        if end.pending > 0 { return none("lần xả cuối ô còn \(end.pending) bản ghi chưa ghi") }
        let anyStart = firstRequest(since: startPost, doneBefore: typedFrom)
        let start = firstRequest(since: startPost, doneBefore: typedFrom, pid: pid)
        if let anyStart, start == nil {
            return none("bộ gõ đổi tiến trình trong ô (pid \(anyStart.pid) rồi \(pid))")
        }
        let low: (created: Int, dropped: Int, index: Int)
        if let start {
            low = (start.created, start.dropped, start.index)
        } else if drains.contains(where: {
            $0.pid == pid && $0.index == 1 && $0.beganNs >= startPost
        }) {
            low = (0, 0, 0)
        } else {
            return none("không có mốc đầu ô (không thấy lần xả theo yêu cầu đầu ô)")
        }

        let inCell = { (recordPid: String, seq: Int) in
            recordPid == pid && seq > low.created && seq <= end.created
        }
        let cellRecords = records.filter { inCell($0.pid, $0.seq) }
        let found = Set(cellRecords.map(\.seq)).count
        let expected = end.created - low.created
        let dropped = end.dropped - low.dropped
        let missing = expected - dropped - found
        if missing != 0 {
            let count = missing > 0 ? "thiếu \(missing)" : "thừa \(-missing)"
            return none("log \(count) bản ghi (cần \(expected), bị bỏ \(dropped), thấy \(found))")
        }
        let duplicateCount = duplicates.filter { inCell($0.pid, $0.seq) }.count
        let cellDrains = drains.filter {
            $0.pid == pid && $0.index > low.index && $0.index <= end.index
        }
        let counts = "drains=\(cellDrains.count) duplicates=\(duplicateCount)"
        let verdict =
            dropped > 0
            ? "dropped records=\(found) dropped=\(dropped) \(counts)"
            : "ok records=\(found) \(counts)"
        return (cellRecords.map(\.line) + cellDrains.map(\.line), verdict)
    }
}

func usage() -> Never {
    fputs(
        "usage: cell-log drained SINCE < LOG\n"
            + "       cell-log cut START_POST TYPED_FROM END_POST STATUS_FILE < LOG\n", stderr)
    exit(2)
}

func readWindow() -> DiagnosticsWindow {
    var window = DiagnosticsWindow()
    while let line = readLine() { window.read(line) }
    return window
}

let arguments = CommandLine.arguments
switch arguments.dropFirst().first {
case "drained":
    guard arguments.count == 3, let since = Int(arguments[2]) else { usage() }
    exit(readWindow().firstRequest(since: since) == nil ? 1 : 0)
case "cut":
    guard arguments.count == 6, let startPost = Int(arguments[2]),
        let typedFrom = Int(arguments[3]),
        let endPost = Int(arguments[4])
    else { usage() }
    let (lines, verdict) = readWindow().cut(
        startPost: startPost, typedFrom: typedFrom, endPost: endPost)
    guard let status = fopen(arguments[5], "w") else {
        fputs("cell-log: cannot write \(arguments[5])\n", stderr)
        exit(2)
    }
    fputs(verdict + "\n", status)
    fclose(status)
    for line in lines { print(line) }
default:
    usage()
}
