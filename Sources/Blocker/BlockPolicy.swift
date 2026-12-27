import Foundation

/// Decides when to bring an allowed app back and when to cover the screen. Knows nothing about real apps.
///
/// Hiding a blocked app is usually enough, because macOS then shows the previous app by itself.
/// The curtain is the last resort for an app that stays in front anyway, and it never outlives the reason for it.
struct BlockPolicy {
    enum Front { case allowed, blocked, own }
    enum Action: Equatable { case none, goBackToLastApp, goBackToFallback }

    static let patience: TimeInterval = 0.4
    static let curtainAfter: TimeInterval = 1.2
    static let calm: TimeInterval = 0.3
    static let retry: TimeInterval = 1

    private(set) var isCurtainUp = false
    private var blockedSince: Date?
    private var allowedSince: Date?
    private var lastGoBack: Date?
    private var isLeaving = false

    /// Takes in which kind of app is in front and says what to do about it.
    mutating func update(_ front: Front, now: Date) -> Action {
        switch front {
        case .blocked:
            allowedSince = nil
            let since = blockedSince ?? now
            blockedSince = since
            if now.timeIntervalSince(since) >= Self.curtainAfter { isCurtainUp = true }
            guard now.timeIntervalSince(since) >= Self.patience,
                  now.timeIntervalSince(lastGoBack ?? .distantPast) >= Self.retry else { return .none }
            // The last app did not help the first time, so the next try goes to a safe one.
            let action: Action = lastGoBack == nil ? .goBackToLastApp : .goBackToFallback
            lastGoBack = now
            return action
        case .own where isCurtainUp && !isLeaving:
            return .none // The menu bar window is open above the curtain.
        case .allowed, .own:
            // An app that keeps pushing forward leaves only tiny gaps, which do not count.
            let since = allowedSince ?? now
            allowedSince = since
            if isLeaving || now.timeIntervalSince(since) >= Self.calm { self = BlockPolicy() }
            return .none
        }
    }

    /// The user clicked the button on the curtain: it goes away as soon as the blocked app is not in front.
    mutating func leave(now: Date) {
        isLeaving = true
        lastGoBack = now
    }
}
