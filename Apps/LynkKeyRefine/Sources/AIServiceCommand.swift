import Foundation
import LynkKeyRefine
import LynkKeyShared

/// The helper run by the Settings window for one question about an AI service
/// (`AIServiceRequest`), instead of waiting for the input method.
enum AIServiceCommand {
    static let keys = KeychainKeys(
        name: (Bundle.main.bundleIdentifier ?? "LynkKeyRefine") + ".ai-service")

    static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
        guard arguments.dropFirst().first == AIServiceRequest.argument else { return }
        let input = FileHandle.standardInput.readDataToEndOfFile()
        guard let request = try? JSONDecoder().decode(AIServiceRequest.self, from: input) else {
            exit(2)
        }
        Task.detached {
            let reply: AIServiceReply
            if case .correct(let text) = request {
                reply = await correct(text)
            } else {
                reply = await ServiceDesk(keys: keys).answer(request)
            }
            if let data = try? JSONEncoder().encode(reply) {
                try? FileHandle.standardOutput.write(contentsOf: data)
            }
            exit(0)
        }
        dispatchMain()
    }

    private static func correct(_ text: String) async -> AIServiceReply {
        let settings = SettingsStore.appGroup()?.load() ?? .defaults
        let service = settings.aiService
        let input = RefineInput(app: "Lynk Key", before: "", selection: text, after: "")
        do throws(RefineError) {
            let answer = try await AIRunner(phrases: PhraseBook.bundled).run(
                .correct, input, with: service.map { .init($0, keys: keys) } ?? .onDevice,
                personal: Personal(
                    voice: settings.voice, ownWords: settings.ownWords, name: settings.chatName))
            let changes = TextChanges(from: text, to: answer.text)
            return .corrected(changes.text, changes: changes.changes.count)
        } catch {
            return .failed(error.problem(service?.name ?? ""))
        }
    }
}

#if DEBUG
    /// Debug only: `LynkKeyRefine --try-jobs` reads `[Job]` on stdin and prints each answer with its
    /// time, through the service in use or, with `--on-device`, the AI of this Mac. Only this
    /// helper can read the key.
    enum TryJobsCommand {
        struct Job: Codable {
            var name: String
            /// Nil for the next words.
            var action: RefineAction?
            var input: RefineInput
        }

        static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
            guard arguments.dropFirst().first == "--try-jobs" else { return }
            let data = FileHandle.standardInput.readDataToEndOfFile()
            guard let jobs = try? JSONDecoder().decode([Job].self, from: data) else { exit(2) }
            Task.detached {
                let settings = SettingsStore.appGroup()?.load() ?? .defaults
                let service = arguments.contains("--on-device") ? nil : settings.aiService
                let account =
                    service.map { AIRunner.Account($0, keys: AIServiceCommand.keys) } ?? .onDevice
                print("dùng: \(service?.name ?? "AI của Mac")")
                let runner = AIRunner(phrases: PhraseBook.bundled)
                for job in jobs {
                    let start = ContinuousClock.now
                    var answer: String
                    do throws(RefineError) {
                        if let action = job.action {
                            answer = try await runner.run(action, job.input, with: account).text
                        } else {
                            answer = try await runner.next(job.input, with: account) ?? "–"
                        }
                    } catch { answer = "LỖI \(error)" }
                    let time = (ContinuousClock.now - start).formatted(
                        .units(allowed: [.milliseconds], width: .narrow))
                    print("[\(job.name)] \(time)\n   \(job.input.selection)\n → \(answer)")
                }
                exit(0)
            }
            dispatchMain()
        }
    }
#endif

extension PhraseBook {
    /// The word list this helper carries.
    @Sendable static func bundled() -> PhraseBook? {
        Bundle.main.url(forResource: "Viet74K", withExtension: "txt")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            .map(PhraseBook.init(list:))
    }
}
