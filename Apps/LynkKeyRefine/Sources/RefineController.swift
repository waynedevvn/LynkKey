import AppKit
import LynkKeyRefine
import LynkKeyShared

/// Receives the input method's requests, asks the AI, and quits when nothing more comes.
@MainActor
final class RefineController {
    private let appGroup: String
    private let runner = AIRunner(phrases: PhraseBook.bundled)
    private var port: RefinePort?
    private var asked: (id: UUID, task: Task<Void, Never>)?
    private var idle: Task<Void, Never>?
    private var reading: ReadingService?
    private var settingsObserver: SettingsChangeObserver?
    private lazy var anywhere = AnywhereButton { [weak self] in self?.reading?.open($0) }
    private lazy var checker = WritingChecker { [weak self] in self?.tell($0) }

    /// How long the helper waits for the next request, in seconds.
    private static let standby = 180

    /// Nil when the port is taken: another helper is already there.
    init?(appGroup: String) {
        self.appGroup = appGroup
        port = RefinePort(name: RefinePort.helperName(appGroup: appGroup)) { [weak self] in
            self?.receive($0)
        }
        guard port != nil else { return nil }
        reading = ReadingService(
            reader: { [unowned self] in self.reader },
            inUse: { [weak self] isInUse in
                if isInUse { self?.idle?.cancel() } else { self?.waitIdle() }
            })
        settingsObserver = SettingsStore.appGroup()?.observeChanges { [weak self] in
            MainActor.assumeIsolated { self?.followAnywhere() }
        }
        followAnywhere()
    }

    /// The button beside text in any app, while the user wants it and macOS lets it.
    private func followAnywhere() {
        let isWanted = SettingsStore.appGroup()?.load().offersAnywhere ?? false
        Task {
            if isWanted, await Permission.selection.isGranted() {
                anywhere.start()
                idle?.cancel()
            } else {
                anywhere.stop()
                waitIdle()
            }
        }
    }

    private func offerAnywhere(isAsked: Bool) {
        Task {
            if await Permission.selection.isGranted() { return followAnywhere() }
            reading?.lead(through: .selection, atOnce: isAsked) { [weak self] isGranted in
                if !isGranted, let store = SettingsStore.appGroup() {
                    var settings = store.load()
                    settings.offersAnywhere = false
                    store.save(settings)
                }
                self?.followAnywhere()
            }
        }
    }

    private func receive(_ message: RefineMessage) {
        if !(reading?.isOpen ?? false) { waitIdle() }
        switch message {
        case .prepare:
            Task { await asking.prepare() }
        case .readScreen: reading?.readScreen()
        case .readCopied: reading?.readCopied()
        case .offerAnywhere(let isAsked): offerAnywhere(isAsked: isAsked)
        case .refine(let request, .replyHere(let note)):
            answerHere(request, note)
        case .refine(let request, let action):
            refine(request, action)
        case .check(let request, let help):
            let asking = asking(whileWritingIn: request.app)
            checker.ownWords = asking.personal.ownWords
            checker.check(request, help, app: Self.name(of: request.app), asking: asking)
        case .ignore(let mistake):
            checker.refuse(mistake)
        case .cancel(let id):
            checker.cancel(id)
            if asked?.id == id { asked?.task.cancel() }
        case .answer, .failed, .found, .suggestion:
            break
        }
    }

    private func refine(_ request: RefineRequest, _ action: RefineAction) {
        asked?.task.cancel()
        let asking = asking
        let input = RefineInput(
            app: Self.name(of: request.app), before: request.before, selection: request.selection,
            after: request.after)
        let task = Task {
            let message: RefineMessage
            do throws(RefineError) {
                let answer = try await asking.run(action, input)
                message = Self.answer(answer, to: request, action)
            } catch .cancelled {
                return
            } catch {
                message = .failed(id: request.id, error.problem(asking.name))
            }
            tell(message)
        }
        asked = (request.id, task)
    }

    private func answerHere(_ request: RefineRequest, _ note: String) {
        asked?.task.cancel()
        let asking = asking
        let name = Self.name(of: request.app)
        let task = Task {
            guard await Permission.selection.isGranted() else {
                tell(.failed(id: request.id, .needsPermission))
                reading?.lead(through: .selection) { _ in }
                return
            }
            // The app the request names, and only while it is the one the user is in.
            guard let front = NSWorkspace.shared.frontmostApplication,
                front.bundleIdentifier == request.app
            else { return tell(.failed(id: request.id, .noConversation)) }
            let (pid, user) = (front.processIdentifier, asking.personal.name)
            let talk = await Task.detached { OtherApp.conversation(in: pid, user: user) }.value
            guard !Task.isCancelled else { return }
            guard let talk else { return tell(.failed(id: request.id, .noConversation)) }
            do throws(RefineError) {
                let choices = try await runner.answers(
                    in: talk, app: name, draft: request.selection, wish: note,
                    with: asking.account, personal: asking.personal)
                tell(.answer(id: request.id, text: choices.text, changes: []))
            } catch .cancelled {
                return
            } catch {
                tell(.failed(id: request.id, error.problem(asking.name)))
            }
        }
        asked = (request.id, task)
    }

    static func answer(
        _ answer: RefineAnswer, to request: RefineRequest, _ action: RefineAction
    ) -> RefineMessage {
        guard action.replaces else {
            return .answer(id: request.id, text: answer.text, changes: [])
        }
        // `TextChanges` keeps the spaces around the original, which models drop.
        let new = TextChanges(from: request.selection, to: answer.text).text
        guard action == .correct else { return .answer(id: request.id, text: new, changes: []) }
        return .answer(
            id: request.id, text: new,
            changes: TextChanges(from: new, to: request.selection).mistakes)
    }

    private func waitIdle() {
        idle?.cancel()
        guard !anywhere.isOn else { return }
        idle = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.standby))
            guard !Task.isCancelled else { return }
            self?.leave()
        }
    }

    private func leave() {
        port?.close()
        port = nil
        Task {
            await Task.detached { RefinePort.flush() }.value
            exit(0)
        }
    }

    private func tell(_ message: RefineMessage) {
        RefinePort.send(message, to: RefinePort.inputMethodName(appGroup: appGroup))
    }

    private static func name(of app: String) -> String {
        NSRunningApplication.runningApplications(withBundleIdentifier: app).first?.localizedName
            ?? app
    }

    /// For a text the user selected in any app (D47).
    private var reader: ReadingDesk.Reader {
        let asking = asking
        return .init(name: asking.name) { text, app, language throws(RefineError) in
            try await asking.runner.read(text, in: app, to: language, with: asking.account)
        } answer: { message, note, app throws(RefineError) in
            try await asking.run(
                .reply(to: message, note: note),
                RefineInput(app: app, before: "", selection: "", after: "")
            ).text
        }
    }

    /// For what the user asks.
    private var asking: Asking { asking { $0.aiService } }

    /// For what is read without being asked.
    private func asking(whileWritingIn app: String) -> Asking { asking { $0.reader(in: app) } }

    private func asking(_ choose: (LynkKeySettings) -> AIService?) -> Asking {
        let settings = SettingsStore.appGroup()?.load() ?? .defaults
        let service = choose(settings)
        return Asking(
            runner: runner, name: service?.name ?? "",
            account: service.map { .init($0, keys: AIServiceCommand.keys) } ?? .onDevice,
            personal: Personal(
                voice: settings.voice, ownWords: settings.ownWords, name: settings.chatName))
    }

    private struct Asking: WritingAsking {
        let runner: AIRunner
        let name: String
        let account: AIRunner.Account
        let personal: Personal

        func run(
            _ action: RefineAction, _ input: RefineInput
        ) async throws(RefineError) -> RefineAnswer {
            try await runner.run(action, input, with: account, personal: personal)
        }
        func correct(_ input: RefineInput) async throws(RefineError) -> RefineAnswer {
            try await runner.run(
                .correct, input, with: account, personal: personal, unfinished: true)
        }
        func next(_ input: RefineInput) async throws(RefineError) -> String? {
            try await runner.next(input, with: account)
        }
        func prepare() async { await runner.prepare(account) }
    }
}
