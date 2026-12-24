import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

#if canImport(FoundationModels)
    import FoundationModels
#endif

/// The AI of this Mac (Apple Intelligence, macOS 26 and later): needs no key and no connection, and
/// the text stays on the Mac. It is a small model, so it is asked in its own way and its
/// corrections are held to what a misspelling looks like (`TextChanges.careful`).
public enum OnDeviceAI {
    /// Whether it can be used now: the Mac can run it, and the user turned Apple Intelligence on.
    public static var isAvailable: Bool {
        #if canImport(FoundationModels)
            if #available(macOS 26, *) { return model.isAvailable }
        #endif
        return false
    }

    /// - Parameter examples: texts and the answers wanted, as earlier turns.
    static func ask(
        _ text: String, instructions: String, examples: [(String, String)] = []
    ) async throws(RefineError) -> String {
        #if canImport(FoundationModels)
            if #available(macOS 26, *) {
                guard model.isAvailable else { throw .noService }
                var entries: [Transcript.Entry] = [
                    .instructions(
                        .init(
                            segments: [.text(.init(content: instructions))], toolDefinitions: []))
                ]
                for (question, answer) in examples {
                    entries.append(
                        .prompt(.init(segments: [.text(.init(content: question))])))
                    entries.append(
                        .response(
                            .init(assetIDs: [], segments: [.text(.init(content: answer))])))
                }
                let session = LanguageModelSession(
                    model: model, transcript: Transcript(entries: entries))
                do {
                    return try await session.respond(
                        to: text, options: GenerationOptions(sampling: .greedy)
                    ).content
                } catch {
                    throw Task.isCancelled ? .cancelled : .failed
                }
            }
        #endif
        throw .noService
    }

    /// Loads the model, so that the next request does not wait for it.
    static func prepare() {
        #if canImport(FoundationModels)
            if #available(macOS 26, *), model.isAvailable {
                LanguageModelSession(model: model).prewarm()
            }
        #endif
    }

    #if canImport(FoundationModels)
        /// The text is the user's own and only changed, so the guardrails for new content do not fit.
        @available(macOS 26, *)
        private static var model: SystemLanguageModel {
            SystemLanguageModel(guardrails: .permissiveContentTransformations)
        }
    #endif
}
