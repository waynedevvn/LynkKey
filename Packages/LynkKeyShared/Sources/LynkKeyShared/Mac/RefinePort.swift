import Foundation

/// Receives `RefineMessage`s from the other process, in memory only. The sandbox lets the input
/// method use port names that begin with its App Group.
///
/// Another process of the same user can take the name first or send messages: the input method
/// only acts on the ID it waits for (`RefineMessage`), but for `.page`, which only decides whether
/// words are underlined.
@MainActor
public final class RefinePort {
    public nonisolated static func helperName(appGroup: String) -> String { appGroup + ".refine" }
    public nonisolated static func inputMethodName(appGroup: String) -> String {
        appGroup + ".refine.input"
    }

    private let port: CFMessagePort
    private let source: CFRunLoopSource

    /// Keeps the handler alive for the C callback.
    private final class Receiver {
        let handler: @MainActor (RefineMessage) -> Void
        init(_ handler: @escaping @MainActor (RefineMessage) -> Void) { self.handler = handler }
    }

    /// Calls `handler` on the main thread for every message; anything else sent to the port is
    /// ignored. Nil when the name is taken or refused.
    public init?(name: String, handler: @escaping @MainActor (RefineMessage) -> Void) {
        let receiver = Unmanaged.passRetained(Receiver(handler))
        var context = CFMessagePortContext(
            version: 0, info: receiver.toOpaque(), retain: nil, release: nil, copyDescription: nil)
        // True when this process already has a port of that name, which is returned instead.
        var taken: DarwinBoolean = false
        let created = CFMessagePortCreateLocal(
            nil, name as CFString,
            { _, _, data, info in
                guard let info, let data = data as Data?,
                    let message = try? JSONDecoder().decode(RefineMessage.self, from: data)
                else { return nil }
                let receiver = Unmanaged<Receiver>.fromOpaque(info).takeUnretainedValue()
                // The port's source is on the main run loop.
                MainActor.assumeIsolated { receiver.handler(message) }
                return nil
            }, &context, &taken)
        guard let created, !taken.boolValue,
            let source = CFMessagePortCreateRunLoopSource(nil, created, 0)
        else {
            receiver.release()
            return nil
        }
        port = created
        self.source = source
        self.receiver = receiver
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }

    private let receiver: Unmanaged<Receiver>

    /// Stops receiving and gives the name back.
    public func close() {
        guard CFMessagePortIsValid(port) else { return }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        CFMessagePortInvalidate(port)
        receiver.release()
    }

    /// Messages leave here one by one. macOS queues a single message for a port, so a send waits
    /// while the other side is busy: never on the thread that handles keys. Remote ports are made
    /// here only: Core Foundation shares one per name, and two threads using it lose messages.
    private nonisolated static let sending = DispatchQueue(label: "lynkkey.refine.send")

    /// Sends `message` in order and returns at once.
    ///
    /// - Parameters:
    ///   - wait: how long the other side may take to start listening.
    ///   - undelivered: called on the main thread when nobody took the message.
    public nonisolated static func send(
        _ message: RefineMessage, to name: String, waiting wait: TimeInterval = 0,
        undelivered: (@MainActor @Sendable () -> Void)? = nil
    ) {
        sending.async {
            if !deliver(message, to: name, by: Date() + wait), let undelivered {
                DispatchQueue.main.async { MainActor.assumeIsolated { undelivered() } }
            }
        }
    }

    private nonisolated static func deliver(
        _ message: RefineMessage, to name: String, by deadline: Date
    ) -> Bool {
        guard let data = try? JSONEncoder().encode(message) else { return false }
        var remote = CFMessagePortCreateRemote(nil, name as CFString)
        while remote == nil, Date() < deadline {
            Thread.sleep(forTimeInterval: 0.02)
            remote = CFMessagePortCreateRemote(nil, name as CFString)
        }
        guard let remote else { return false }
        return CFMessagePortSendRequest(remote, 0, data as CFData, 5, 0, nil, nil)
            == kCFMessagePortSuccess
    }

    /// Waits until every message is on its way. Call it before the process quits.
    public nonisolated static func flush() { sending.sync {} }
}
