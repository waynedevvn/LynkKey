import LynkKeyShared

/// Where the keys of the AI services are; memory in tests.
public protocol KeyStoring: Sendable {
    /// The key kept for `service`; nil when there is none, or when it was kept for another address:
    /// any process can change the settings, and must not send a key elsewhere that way.
    func key(for service: AIService) -> String?
    func keep(_ key: String, for service: AIService) -> Bool
    func remove(_ id: String)
}
