import Foundation

/// A crash of the input method, from the report macOS writes for it
/// (`~/Library/Logs/DiagnosticReports/LynkKeyInputMethod-….ips`): only its time and exception
/// are read, the rest of the file never leaves it (D8).
struct InputMethodCrash: Equatable, Sendable {
    let date: Date
    /// "EXC_CRASH"; nil when the report names none.
    let exceptionType: String?
    /// "SIGSEGV"; nil when the report names none.
    let signal: String?

    /// The input method's executable (PRODUCT_NAME in project.yml), which macOS puts first
    /// in the report's file name.
    static let fileNamePrefix = "LynkKeyInputMethod-"
    static let fileExtension = "ips"

    static let reportsDirectory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/DiagnosticReports", isDirectory: true)

    static func isReportName(_ name: String) -> Bool {
        name.hasPrefix(fileNamePrefix) && name.hasSuffix("." + fileExtension)
    }

    /// An `.ips` file is a JSON header line, then the report as one JSON object. Nil when the
    /// header is not a JSON object; its `timestamp` gives the date, else `modified`.
    init?(ips data: Data, modified: Date) {
        let newline = data.firstIndex(of: UInt8(ascii: "\n")) ?? data.endIndex
        guard
            let header = try? JSONSerialization.jsonObject(with: data[..<newline]) as? [String: Any]
        else {
            return nil
        }
        let body =
            newline < data.endIndex
            ? (try? JSONSerialization.jsonObject(with: data[data.index(after: newline)...]))
                as? [String: Any]
            : nil
        let exception = body?["exception"] as? [String: Any]
        self.date = (header["timestamp"] as? String).flatMap(Self.timestamp) ?? modified
        self.exceptionType = exception?["type"] as? String
        self.signal = exception?["signal"] as? String
    }

    init(date: Date, exceptionType: String?, signal: String?) {
        self.date = date
        self.exceptionType = exceptionType
        self.signal = signal
    }

    /// "EXC_CRASH (SIGSEGV)", either part alone, or nil.
    var exceptionName: String? {
        switch (exceptionType, signal) {
        case (let type?, let signal?): "\(type) (\(signal))"
        case (let type?, nil): type
        case (nil, let signal?): signal
        case (nil, nil): nil
        }
    }

    /// The header's `timestamp`, local time with hundredths and the zone offset.
    static func timestamp(_ text: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        for format in ["yyyy-MM-dd HH:mm:ss.SS Z", "yyyy-MM-dd HH:mm:ss Z"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return date }
        }
        return nil
    }

    /// The input method's crashes whose report was written since `date`, newest first. A
    /// missing or unreadable folder or file counts as no crash.
    static func recent(
        in directory: URL = reportsDirectory, since date: Date,
        fileManager: FileManager = .default
    ) -> [InputMethodCrash] {
        let files =
            (try? fileManager.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files.compactMap { file -> InputMethodCrash? in
            guard isReportName(file.lastPathComponent),
                let modified = try? file.resourceValues(forKeys: [.contentModificationDateKey])
                    .contentModificationDate,
                modified >= date,
                let data = try? Data(contentsOf: file)
            else { return nil }
            return InputMethodCrash(ips: data, modified: modified)
        }
        .sorted { $0.date > $1.date }
    }
}
