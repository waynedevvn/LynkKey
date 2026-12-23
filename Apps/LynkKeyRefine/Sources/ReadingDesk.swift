import AppKit
import LynkKeyRefine
import LynkKeyShared
import Observation

/// Tells the user what a text they selected in any app says (D47), and writes their answer to it.
@MainActor
@Observable
final class ReadingDesk {
    enum State: Equatable {
        case reading
        case read(Reading, byThisMac: Bool)
        /// The translator of this Mac has not the languages yet.
        case needsLanguages
        /// The picture has no text, or nothing was copied.
        case nothing(isPicture: Bool)
        case failed(RefineProblem)
    }

    enum Answer: Equatable {
        case none, writing
        case written(String)
        case failed(RefineProblem)
    }

    /// Who reads and writes: the service in use, or this Mac.
    struct Reader: Sendable {
        /// Empty for this Mac.
        var name: String
        var read: @Sendable (String, String, RefineLanguage) async throws(RefineError) -> Reading
        var answer: @Sendable (String, String, String) async throws(RefineError) -> String
    }

    private(set) var text = ""
    private(set) var state = State.reading
    private(set) var answer = Answer.none
    /// What the user wants to answer, in any language.
    var note = ""

    @ObservationIgnored private var app = ""
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private let reader: () -> Reader

    init(reader: @escaping () -> Reader) { self.reader = reader }

    var language: RefineLanguage { .toRead(text) }

    /// - Parameter app: the name of the app the text is in.
    func open(_ text: String, in app: String) {
        self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.app = app
        note = ""
        read()
    }

    func open(_ picture: CGImage) {
        open("", in: "a picture")
        task?.cancel()
        state = .reading
        task = Task {
            let found = (try? await PictureText.read(picture)) ?? ""
            guard !Task.isCancelled else { return }
            if found.isEmpty {
                state = .nothing(isPicture: true)
            } else {
                open(found, in: "a picture")
            }
        }
    }

    /// There is nothing to read in the clipboard.
    func openEmpty() {
        close()
        state = .nothing(isPicture: false)
    }

    func read() {
        task?.cancel()
        (state, answer) = (.reading, .none)
        let (reader, text, app, language) = (reader(), text, app, language)
        task = Task {
            let new: State
            do throws(RefineError) {
                new = .read(
                    try await reader.read(text, app, language), byThisMac: reader.name.isEmpty)
            } catch .cancelled {
                return
            } catch .noService {
                let state = await MacTranslation.state(for: text, to: language)
                new = state == .needsDownload ? .needsLanguages : .failed(.noService)
            } catch {
                new = .failed(error.problem(reader.name))
            }
            if !Task.isCancelled { state = new }
        }
    }

    func writeAnswer() {
        let wish = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wish.isEmpty, answer != .writing else { return }
        answer = .writing
        let (reader, text, app) = (reader(), text, app)
        task = Task {
            let new: Answer
            do throws(RefineError) {
                new = .written(try await reader.answer(text, wish, app))
            } catch .cancelled {
                return
            } catch {
                new = .failed(error.problem(reader.name))
            }
            if !Task.isCancelled { answer = new }
        }
    }

    func close() {
        task?.cancel()
        (text, note, state, answer) = ("", "", .reading, .none)
    }
}
