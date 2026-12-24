#if DEBUG
    import AppKit
    import LynkKeyRefine
    import LynkKeyShared

    /// Debug only: `--capture-reading` shows the reading panel over a page of its own, light and dark,
    /// with an answer made up here, for a recording of the screen. Nothing is sent.
    @MainActor
    enum ReadingCapture {
        static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
            guard arguments.contains("--capture-reading") else { return }
            NSApplication.shared.setActivationPolicy(.accessory)
            Task {
                for isDark in [false, true] { await show(isDark: isDark) }
                exit(0)
            }
            NSApplication.shared.run()
        }

        private static func show(isDark: Bool) async {
            let page = CapturePage(isDark: isDark)
            let reading = Reading(
                kind: .message,
                translation: "Chào bạn, bản thiết kế đã xong. Bạn xem giúp mình trước thứ Sáu nhé?",
                points: ["Bản thiết kế đã xong", "Cần bạn xem trước thứ Sáu"],
                terms: [.init(term: "EOD", meaning: "cuối ngày làm việc")])
            let desk = ReadingDesk {
                .init(name: "DeepSeek") { _, _, _ throws(RefineError) in
                    try? await Task.sleep(for: .seconds(1.5))
                    return reading
                } answer: { _, _, _ throws(RefineError) in
                    "Sure, I will look at it today."
                }
            }
            let panel = ReadingPanel(desk: desk) {}
            try? await Task.sleep(for: .seconds(1))
            print("reading-\(isDark ? "dark" : "light")")
            desk.open("Hey, the design is done. Can you review it by EOD Friday?", in: "Mail")
            panel.open(at: CGPoint(x: page.place.minX + 60, y: page.place.minY))
            try? await Task.sleep(for: .seconds(3.5))
            desk.note = "ok mình xem hôm nay"
            desk.writeAnswer()
            try? await Task.sleep(for: .seconds(2))
            panel.close()
            page.close()
            try? await Task.sleep(for: .seconds(0.6))
        }
    }
#endif
