/// The client calls of one key in order, with their start and end on `PerfLog.now()`, for
/// the Debug perf log (D8: call kinds and times only, never text).
///
/// The first `capacity` calls are kept and later ones only counted, so recording never
/// allocates; the last duration of each kind is kept whatever the overflow.
public struct ClientCallTimeline: Sendable {
    public enum Call: UInt8, Sendable {
        case selectedRange
        /// `selectedRange` asked right after a replacement (`InPlaceClient.selectedRangeAfterReplacement`).
        case probe
        /// `attributedSubstring`.
        case read
        case insertText
        case setMarkedText
    }

    public struct Entry: Equatable, Sendable {
        public var call: Call
        public var startNs: UInt64
        public var endNs: UInt64
    }

    public static let capacity = 8
    private static let unused = Entry(call: .selectedRange, startNs: 0, endNs: 0)

    private var storage: (Entry, Entry, Entry, Entry, Entry, Entry, Entry, Entry) =
        (unused, unused, unused, unused, unused, unused, unused, unused)
    /// Entries kept, at most `capacity`.
    public private(set) var count = 0
    /// Calls past `capacity`, not kept.
    public private(set) var overflow = 0
    /// Time spent in `pause` (the wait for a ⌫ not applied yet, N3), not waiting on the app.
    public private(set) var sleptNs: UInt64 = 0

    /// Duration of the last `selectedRange` (not the probe), -1 if none.
    public private(set) var selectedRangeNs: Int64 = -1
    /// Duration of the last `insertText` or `setMarkedText`, -1 if none.
    public private(set) var insertNs: Int64 = -1
    public private(set) var readNs: Int64 = -1
    public private(set) var probeNs: Int64 = -1
    /// From the first pause to the end of the last `selectedRange` after it, -1 if the key
    /// did not pause.
    public private(set) var waitNs: Int64 = -1
    private var firstPauseNs: UInt64?

    public init() {}

    public subscript(index: Int) -> Entry {
        precondition(index >= 0 && index < count)
        return withUnsafeBytes(of: storage) {
            $0.load(fromByteOffset: index * MemoryLayout<Entry>.stride, as: Entry.self)
        }
    }

    public mutating func record(_ call: Call, startNs: UInt64, endNs: UInt64) {
        let duration = Int64(bitPattern: endNs &- startNs)
        switch call {
        case .selectedRange:
            selectedRangeNs = duration
            if let firstPauseNs { waitNs = Int64(bitPattern: endNs &- firstPauseNs) }
        case .probe: probeNs = duration
        case .read: readNs = duration
        case .insertText, .setMarkedText: insertNs = duration
        }
        guard count < Self.capacity else {
            overflow += 1
            return
        }
        let entry = Entry(call: call, startNs: startNs, endNs: endNs)
        let offset = count * MemoryLayout<Entry>.stride
        withUnsafeMutableBytes(of: &storage) {
            $0.storeBytes(of: entry, toByteOffset: offset, as: Entry.self)
        }
        count += 1
    }

    public mutating func notePause(startNs: UInt64, endNs: UInt64) {
        if firstPauseNs == nil { firstPauseNs = startNs }
        sleptNs &+= endNs &- startNs
    }
}
