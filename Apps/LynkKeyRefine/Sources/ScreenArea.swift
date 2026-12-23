import AppKit

/// The area of the screen the user draws with the pointer, as macOS's own screenshots do.
enum ScreenArea {
    /// Nil when the user pressed Esc.
    static func pick() async -> CGImage? {
        await Task.detached(priority: .userInitiated) {
            let file = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString + ".png")
            defer { try? FileManager.default.removeItem(at: file) }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-i", "-x", "-o", file.path]
            guard (try? process.run()) != nil else { return nil }
            process.waitUntilExit()
            return (try? Data(contentsOf: file)).flatMap(picture)
        }.value
    }

    static func picture(_ data: Data) -> CGImage? {
        CGImageSourceCreateWithData(data as CFData, nil)
            .flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
    }
}
