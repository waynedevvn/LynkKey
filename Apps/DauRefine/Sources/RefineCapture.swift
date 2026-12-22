#if DEBUG
    import AppKit
    import DauRefine
    import DauShared
    import SwiftUI

    /// `DauRefine --capture DIR`: writes the panel in every state, light and dark, as PNG files
    /// and exits. No window is shown and no AI tool runs.
    @MainActor
    enum RefineCapture {
        private struct Sample: RefineAsking {
            func ask(
                _ action: RefineAction, _ input: RefineInput
            ) async throws(RefineError) -> RefineAnswer {
                let vietnamese = RefineController.shownLanguage == .vietnamese
                if case .translate = action {
                    return RefineAnswer(
                        text:
                            "I’ve fixed that bug, but it still fails. Let me check again and update you later.",
                        note: vietnamese
                            ? "Giữ giọng công việc thân mật theo tin nhắn trước."
                            : "Keeps the friendly work tone of the earlier message.")
                }
                return RefineAnswer(
                    text:
                        "Em đã fix cái bug đó rồi nhưng nó still fails, để em check lại rồi em sẽ update cho anh sau.",
                    reasons: [
                        .init(
                            before: "nhưng mà", after: "nhưng",
                            reason: vietnamese ? "Thừa từ" : "Extra word"),
                        .init(
                            before: "fail", after: "fails",
                            reason: vietnamese ? "Chia động từ" : "Verb form"),
                        .init(
                            before: "sẻ", after: "sẽ", reason: vietnamese ? "Sai dấu" : "Wrong mark"
                        ),
                    ])
            }
        }

        static func runIfRequested() {
            let arguments = CommandLine.arguments
            guard let flag = arguments.firstIndex(of: "--capture"), flag + 1 < arguments.count
            else {
                return
            }
            let folder = URL(fileURLWithPath: arguments[flag + 1])
            Task {
                await capture(to: folder)
                exit(0)
            }
            NSApplication.shared.run()
        }

        private static func capture(to folder: URL) async {
            let input = RefineInput(
                app: "Slack", before: "",
                selection:
                    "Em đã fix cái bug đó rồi nhưng mà nó still fail, để em check lại rồi em sẻ update cho anh sau.",
                after: "")
            func model(_ action: RefineAction) async -> RefineModel {
                let model = RefineModel(input: input, action: action, asking: Sample()) { _ in }
                await model.settle()
                return model
            }
            let partly = await model(.correct)
            partly.toggle(0)
            let working = RefineModel(input: input, action: .clarify, asking: Never()) { _ in }
            let changed = await model(.correct)
            changed.accept()
            changed.replaced(ok: false)
            let failed = RefineModel(input: input, action: .correct, asking: Failing()) { _ in }
            await failed.settle()
            let models: [(String, RefineModel)] = [
                ("1-correct", await model(.correct)), ("2-one-refused", partly),
                ("3-translate", await model(.translate(.english))), ("4-working", working),
                ("5-text-changed", changed), ("6-signed-out", failed),
                ("7-nothing", RefineModel(notice: .nothingToRead)),
            ]
            for (name, model) in models {
                for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                    let view = RefineView(model: model, copy: { _ in }, close: {})
                        .environment(\.controlActiveState, .key)
                        .background(Color(nsColor: .windowBackgroundColor))
                    let host = NSHostingView(rootView: view)
                    let window = NSWindow(
                        contentRect: CGRect(origin: .zero, size: host.fittingSize),
                        styleMask: .borderless, backing: .buffered, defer: false)
                    window.appearance = NSAppearance(named: appearance)
                    window.contentView = host
                    host.layoutSubtreeIfNeeded()
                    try? await Task.sleep(for: .milliseconds(150))
                    guard let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
                        continue
                    }
                    host.cacheDisplay(in: host.bounds, to: image)
                    let mode = appearance == .aqua ? "light" : "dark"
                    try? image.representation(using: .png, properties: [:])?
                        .write(to: folder.appendingPathComponent("\(name)-\(mode).png"))
                }
            }
        }

        private struct Never: RefineAsking {
            func ask(_: RefineAction, _: RefineInput) async throws(RefineError) -> RefineAnswer {
                try? await Task.sleep(for: .seconds(600))
                throw .cancelled
            }
        }

        private struct Failing: RefineAsking {
            func ask(_: RefineAction, _: RefineInput) async throws(RefineError) -> RefineAnswer {
                throw .signedOut(.claude)
            }
        }
    }
#endif
