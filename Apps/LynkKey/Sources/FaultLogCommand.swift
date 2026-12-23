#if DEBUG
    import Foundation

    /// Debug only: `LynkKey --write-fault-log <absolute path>` reads the last seven days of Lynk Key's log
    /// (`FaultLogReader`), writes a plain text summary to that one file and exits: 0 written,
    /// 1 not written, 2 unreadable command line. Runs before the app or any reconcile starts.
    enum FaultLogCommand {
        static let flag = "--write-fault-log"
        static let window: TimeInterval = 7 * 24 * 60 * 60

        /// The output path after the flag; nil when missing or not absolute (`open` runs the app
        /// from "/").
        static func outputPath(_ arguments: [String]) -> String? {
            guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else {
                return nil
            }
            let path = arguments[index + 1]
            return path.hasPrefix("/") ? path : nil
        }

        static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
            guard arguments.contains(flag) else { return }
            guard let path = outputPath(arguments) else {
                FileHandle.standardError.write(
                    Data("usage: LynkKey \(flag) <absolute path>\n".utf8))
                exit(2)
            }
            let since = Date(timeIntervalSinceNow: -window)
            let reader = FaultLogReader.standard()
            let result = Result { () throws -> FaultLogScan in
                guard let reader else { throw CocoaError(.featureUnsupported) }
                return try reader.scan(since: since)
            }
            let text = summary(prefix: reader?.subsystemPrefix ?? "-", since: since, result: result)
            do {
                // Not atomic: an atomic write puts a temporary file beside or outside the path.
                try Data(text.utf8).write(to: URL(fileURLWithPath: path))
                exit(0)
            } catch {
                FileHandle.standardError.write(
                    Data("write-fault-log: \(LoggedError.words(error))\n".utf8))
                exit(1)
            }
        }

        static func summary(prefix: String, since: Date, result: Result<FaultLogScan, Error>)
            -> String
        {
            let iso = ISO8601DateFormatter()
            var lines = [
                "write-fault-log", "prefix: \(prefix)", "since: \(iso.string(from: since))",
            ]
            switch result {
            case .failure(let error):
                lines.append("store: failed \(LoggedError.words(error))")
            case .success(let scan):
                lines.append("store: opened")
                lines.append("counts (subsystem level count):")
                for subsystem in scan.counts.keys.sorted() {
                    for level in FaultLogEntry.Level.allCases {
                        if let count = scan.counts[subsystem]?[level] {
                            lines.append("\(subsystem) \(level.rawValue) \(count)")
                        }
                    }
                }
                lines.append("faults: \(scan.faults.count)")
                for entry in scan.faults {
                    lines.append(
                        "\(iso.string(from: entry.date)) \(entry.level.rawValue) \(entry.subsystem) \(entry.category) \(entry.message)"
                    )
                }
            }
            return lines.joined(separator: "\n") + "\n"
        }
    }
#endif
