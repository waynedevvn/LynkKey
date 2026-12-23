#if DEBUG
    import AppKit
    import LynkKeyRefine
    import LynkKeyShared

    /// Debug only: `LynkKeyRefine --try-read` reads texts on stdin, parted by lines of "---", and
    /// prints what each says, through the service in use.
    enum TryReadCommand {
        /// `--try-guide screen|selection`: the guide to a permission, asking macOS for nothing.
        private static func showGuide(_ name: String?) {
            MainActor.assumeIsolated {
                NSApplication.shared.setActivationPolicy(.accessory)
                let guide = PermissionGuide(for: name == "screen" ? .screen : .selection) { _ in
                    exit(0)
                }
                guide.preview()
                withExtendedLifetime(guide) { NSApplication.shared.run() }
            }
        }

        static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
            if arguments.dropFirst().first == "--try-guide" { return showGuide(arguments.last) }
            guard arguments.dropFirst().first == "--try-read" else { return }
            let input = String(
                decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
            Task.detached {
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
