#if DEBUG
    import AppKit
    import LynkKeyRefine
    import LynkKeyShared

    /// Debug only: `LynkKeyRefine --try-read` reads texts on stdin, parted by lines of "---", and
    /// prints what each says, through the service in use; `--try-read <file>` reads a picture.
    enum TryReadCommand {
        /// `--try-guide screen|selection|ask`: the guide to a permission, asking macOS for nothing.
        private static func showGuide(_ name: String?) {
            MainActor.assumeIsolated {
                NSApplication.shared.setActivationPolicy(.accessory)
                let guide = PermissionGuide(for: name == "screen" ? .screen : .selection) { _ in
                    exit(0)
                }
                guide.preview(name == "ask" ? .open : .turnOn)
                withExtendedLifetime(guide) { NSApplication.shared.run() }
            }
        }

        private struct Talk: Decodable {
            var app: String
            /// Who ("me", "them", "?" or a name) and what.
            var lines: [[String]]
            var draft: String
        }

        /// `--try-versions`: `[Talk]` on stdin, asked at the same time.
        private static func writeVersions() {
            let data = FileHandle.standardInput.readDataToEndOfFile()
            guard let talks = try? JSONDecoder().decode([Talk].self, from: data),
                let service = SettingsStore.appGroup()?.load().aiService
            else { exit(2) }
            Task.detached {
                let (runner, account) = (
                    AIRunner(), AIRunner.Account(service, keys: AIServiceCommand.keys)
                )
                let results = await withTaskGroup(of: (Int, String).self) { group in
                    for (index, talk) in talks.enumerated() {
                        group.addTask {
                            let start = ContinuousClock.now
                            let lines = talk.lines.map { line in
                                Conversation.Line(
                                    speaker: ["me": .user, "them": .other, "?": .unknown][line[0]]
                                        ?? .named(line[0]), text: line[1])
                            }
                            var text = talk.draft
                            do throws(RefineError) {
                                let versions = try await runner.versions(
                                    of: talk.draft, in: Conversation(lines: lines), app: talk.app,
                                    with: account)
                                for version in versions { text += "\n   • \(version)" }
                            } catch { text += "\n   LỖI \(error)" }
                            return (index, "[\(index + 1)] \(ContinuousClock.now - start) \(text)")
                        }
                    }
                    var all: [Int: String] = [:]
                    for await (index, text) in group { all[index] = text }
                    return all
                }
                for index in talks.indices { print(results[index] ?? "") }
                exit(0)
            }
            dispatchMain()
        }

        /// `--try-button`: the button beside selected text, for 25 seconds; prints what it reads.
        private static func showButton() {
            MainActor.assumeIsolated {
                NSApplication.shared.setActivationPolicy(.prohibited)
                let button = AnywhereButton {
                    Task {
                        guard let front = NSWorkspace.shared.frontmostApplication else { return }
                        var text = OtherApp.selectedText(in: front.processIdentifier)
                        if text == nil { text = await CopyKey.selectedText() }
                        print("read: \(text ?? "nothing")")
                        fflush(stdout)
                    }
                }
                button.start()
                DispatchQueue.main.asyncAfter(deadline: .now() + 25) { exit(0) }
                withExtendedLifetime(button) { NSApplication.shared.run() }
            }
        }

        /// `--try-window <app name>…`: how each window is read as a conversation. Counts only, as
        /// the messages are other people's.
        private static func readWindows(_ names: ArraySlice<String>) {
            let user = SettingsStore.appGroup()?.load().chatName ?? ""
            for name in names {
                guard
                    let app = NSWorkspace.shared.runningApplications.first(where: {
                        $0.localizedName == name && $0.activationPolicy == .regular
                    })
                else { continue }
                let start = ContinuousClock.now
                let talk = OtherApp.conversation(in: app.processIdentifier, user: user)
                var counts: [String: Int] = [:]
                for line in talk?.lines ?? [] {
                    let kind =
                        switch line.speaker {
                        case .user: "me"
                        case .other: "them"
                        case .named: "named"
                        case .unknown: "?"
                        }
                    counts[kind, default: 0] += 1
                }
                let characters = talk?.lines.map(\.text.count).reduce(0, +) ?? 0
                print(
                    "\(name): \(counts), \(characters) characters, \(ContinuousClock.now - start)")
            }
            exit(0)
        }

        static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
            if arguments.dropFirst().first == "--try-button" { return showButton() }
            if arguments.dropFirst().first == "--try-window" {
                return readWindows(arguments.dropFirst(2))
            }
            if arguments.dropFirst().first == "--try-versions" { return writeVersions() }
            if arguments.dropFirst().first == "--try-guide" { return showGuide(arguments.last) }
            guard arguments.dropFirst().first == "--try-read" else { return }
            let picture = arguments.dropFirst(2).first.flatMap {
                try? Data(contentsOf: URL(fileURLWithPath: $0))
            }.flatMap(ScreenArea.picture)
            let typed =
                picture == nil
                ? String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
                : ""
            Task.detached {
                var input = typed
                if let picture {
                    input = (try? await PictureText.read(picture)) ?? ""
                    print("\(input)\n")
                }
                let settings = SettingsStore.appGroup()?.load() ?? .defaults
                let account =
                    settings.aiService.map {
                        AIRunner.Account($0, keys: AIServiceCommand.keys)
                    } ?? .onDevice
                let runner = AIRunner()
                for text in input.components(separatedBy: "\n---\n") {
                    let start = ContinuousClock.now
                    do throws(RefineError) {
                        let reading = try await runner.read(
                            text, in: "Telegram", to: .toRead(text), with: account)
                        print("== \(ContinuousClock.now - start) \(reading.kind)")
                        print(reading.translation)
                        for point in reading.points { print("•", point) }
                        for item in reading.items {
                            print("-", item.name, "|", item.meaning, "|", item.price ?? "")
                        }
                        for message in reading.messages {
                            print("[\(message.from ?? "?")]\n\(message.text)\n")
                        }
                        for term in reading.terms { print("?", term.term, "=", term.meaning) }
                    } catch {
                        print("== \(error)")
                    }
                    fflush(stdout)
                }
                exit(0)
            }
            dispatchMain()
        }
    }
#endif
