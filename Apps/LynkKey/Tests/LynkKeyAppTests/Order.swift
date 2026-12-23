import Foundation
import Testing

/// One log shared by the fakes, to check the order of calls across them.
@MainActor final class Order { var log: [String] = [] }
