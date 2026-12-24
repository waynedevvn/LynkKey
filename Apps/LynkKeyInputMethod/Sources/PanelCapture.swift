#if DEBUG
    import AppKit
    import LynkKeyInputMethodCore
    import LynkKeyShared
    import SwiftUI

    /// Debug only: `--capture-panels` shows every panel of the input method once, light and dark, over
    /// a page of its own, for a recording of the screen. It prints when each one opens.
    @MainActor
    enum PanelCapture {
        static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
            guard arguments.contains("--capture-panels") else { return }
            NSApplication.shared.setActivationPolicy(.accessory)
            Task {
                for isDark in [false, true] { await show(isDark: isDark) }
                exit(0)
            }
            NSApplication.shared.run()
        }

        private static let start = ContinuousClock.now

        private static func say(_ name: String) {
            let time = (ContinuousClock.now - start) / .seconds(1)
            print(String(format: "%.2f %@", time, name))
            fflush(stdout)
        }

        private static func wait(_ seconds: Double) async {
            try? await Task.sleep(for: .seconds(seconds))
        }

        private static func show(isDark: Bool) async {
            let mode = isDark ? "dark" : "light"
            let page = CapturePage(isDark: isDark)
            let place = page.place
            await wait(1)

            say("menubar-\(mode)")
            let state = MenuBarState()
            let menu = MenuBarView(
                state: state, read: { _ in }, openSettings: {}, update: {}, quit: {})
            let panel = FloatingPanel(menu)
            let screen = NSScreen.screens.first?.visibleFrame ?? .zero
            let size = MenuBarView.size(hasUpdate: false)
            let frame = CGRect(
                x: 900, y: screen.maxY - 6 - size.height, width: size.width, height: size.height)
            panel.show(
                menu, in: frame.insetBy(dx: -MenuBarView.margin, dy: -MenuBarView.margin),
                from: UnitPoint(x: 0.5, y: 0))
            await wait(2)
            panel.hide()
            await wait(0.8)

            say("button-\(mode)")
            let button = FloatingPanel(SelectionButtonView(title: "Lynk Key") {})
            button.show(at: CGPoint(x: place.maxX, y: place.minY), lineHeight: place.height)
            await wait(1.5)
            button.hide()
            await wait(0.6)

            let popover = AnchoredPopover()
            let offer = RefineOffer(
                text: CapturePage.text, isSelected: true, hasService: true, hasCopied: true)
            let request = RefineMenuView.State()
            say("menu-\(mode)")
            popover.show(RefineMenuView(offer: offer, state: request) { _ in }, at: place)
            await wait(1.8)
            say("menu-more-\(mode)")
            request.showsMore = true
            popover.show(RefineMenuView(offer: offer, state: request) { _ in }, at: place)
            await wait(1.8)
            popover.close()
            await wait(0.6)

            let words = page.words.map { word in
                TextShimmer.Word(
                    range: word.range, line: word.line, font: page.font, rect: word.rect)
            }
            say("working-\(mode)")
            let bar = FloatingPanel(result(.correct, .working))
            bar.show(result(.correct, .working), by: place, margin: ResultBarView.margin)
            TextShimmer.wait(words, lines: [place])
            await wait(2.8)
            say("fixed-\(mode)")
            TextShimmer.reveal(words, lines: [place], changes: [words[2].range, words[6].range])
            bar.show(
                result(.correct, .shown(changes: 2, original: false)), by: place,
                margin: ResultBarView.margin)
            await wait(2)
            say("better-\(mode)")
            bar.show(
                result(.clarify, .shown(changes: 0, original: false)), by: place,
                margin: ResultBarView.margin)
            await wait(1.5)
            say("failed-\(mode)")
            bar.show(result(.clarify, .failed(.offline)), by: place, margin: ResultBarView.margin)
            await wait(1.5)
            bar.hide()
            await wait(0.6)

            say("words-\(mode)")
            popover.show(
                OtherWordsView(words: ["hỗ trợ", "xem qua", "góp ý", "kiểm tra"]) { _ in },
                at: place)
            await wait(1.5)
            popover.close()
            await wait(0.6)
            if let view = ReaderView(
                "tone: Lịch sự, hơi vội\ntakeaway: Bạn đã gửi báo cáo và cần chị xem\nunclear: Cần xem trước lúc nào\nbetter: Ghi rõ hạn chót"
            ) {
                say("reader-\(mode)")
                popover.show(ReaderCardView(view: view), at: place)
                await wait(1.8)
                popover.close(atOnce: true)
            }
            await showHints(at: place, mode)
            page.close()
        }

        /// What comes by itself when the user pauses.
        private static func showHints(at place: CGRect, _ mode: String) async {
            let mistake = Mistake(location: 0, before: "sem", after: "xem", isSpelling: true)
            let caret = CGPoint(x: place.maxX, y: place.minY)
            say("next-words-\(mode)")
            let hint = FloatingPanel(WritingHintView(suggestion: "trước thứ Sáu") {})
            hint.show(at: caret, lineHeight: place.height)
            await wait(1.4)
            say("mistake-\(mode)")
            hint.show(
                WritingHintView(mistake: mistake, others: 1) {}, at: caret,
                lineHeight: place.height)
            await wait(1.4)
            hint.hide()
            await wait(0.5)

            say("versions-\(mode)")
            let versions = FloatingPanel(
                VersionsView(versions: [
                    "Em gửi báo cáo rồi, chị xem giúp em nhé.",
                    "Báo cáo em gửi rồi ạ, chị xem giúp em.",
                ]) { _ in })
            versions.show(at: caret, lineHeight: place.height)
            await wait(1.6)
            versions.hide()
            await wait(0.5)

            say("chat-question-\(mode)")
            let question = FloatingPanel(
                ChatQuestionView(app: "Zalo", service: "DeepSeek") { _ in })
            question.show(at: caret, lineHeight: place.height)
            await wait(1.4)
            question.hide()
            await wait(0.5)

            say("word-\(mode)")
            let word = AnchoredPopover()
            word.show(
                WordView(mistake: mistake, applied: false, others: 1) { _ in }, at: place)
            await wait(1.4)
            word.close(atOnce: true)
        }

        private static func result(
            _ action: RefineAction, _ stage: ResultBarView.Stage
        ) -> ResultBarView {
            ResultBarView(action: action, stage: stage, hover: { _ in }, act: { _ in })
        }
    }
#endif
