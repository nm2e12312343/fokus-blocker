import Foundation
import Testing
@testable import Blocker

/// Plays an imaginary Mac second by second: who is in front, and what the policy does about it.
private struct Desk {
    typealias Front = BlockPolicy.Front
    var policy = BlockPolicy()
    var time = 0.0
    var actions: [BlockPolicy.Action] = []
    /// Seconds the curtain covered an allowed app, and covered anything at all.
    var inTheWay = 0.0
    var covered = 0.0
    var longestInTheWay = 0.0
    private var current = 0.0
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    var now: Date { start + time }

    /// Lets time pass with `front` answering for each moment. Looks every 0.05 s.
    mutating func pass(_ seconds: Double, _ front: (Double) -> Front) {
        let end = time + seconds
        while time < end - 0.001 {
            let f = front(time)
            let action = policy.update(f, now: now)
            if action != .none { actions.append(action) }
            if policy.isCurtainUp { covered += 0.05 }
            current = policy.isCurtainUp && f == .allowed ? current + 0.05 : 0
            if current > 0 { inTheWay += 0.05 }
            longestInTheWay = max(longestInTheWay, current)
            time += 0.05
        }
    }
    mutating func pass(_ seconds: Double, _ front: Front) { pass(seconds) { _ in front } }
}

@Test func oneClickOnTheBrowserNeedsNoCurtain() {
    var desk = Desk()
    desk.pass(1, .allowed); desk.pass(0.3, .blocked); desk.pass(5, .allowed)
    #expect(desk.covered == 0)
    #expect(desk.actions.isEmpty) // macOS shows the previous app by itself.
}

@Test func twoQuickClicksNeedNoCurtain() {
    var desk = Desk()
    for _ in 0..<2 { desk.pass(0.3, .blocked); desk.pass(1, .allowed) }
    #expect(desk.covered == 0)
}

@Test func hammeringTheDockIconNeverCoversClaudeForLong() {
    var desk = Desk()
    for _ in 0..<20 { desk.pass(0.3, .blocked); desk.pass(0.2, .allowed) }
    desk.pass(5, .allowed)
    #expect(!desk.policy.isCurtainUp)
    #expect(desk.longestInTheWay <= 0.35)
}

@Test func slowBrowserIsSentBackWithoutCurtain() {
    var desk = Desk()
    desk.pass(1.1, .blocked); desk.pass(3, .allowed)
    #expect(desk.covered == 0)
    #expect(desk.actions == [.goBackToLastApp])
}

@Test func appThatStaysInFrontGetsCoveredUntilItLeaves() {
    var desk = Desk()
    desk.pass(1.5, .blocked)
    #expect(desk.policy.isCurtainUp)
    desk.pass(60, .blocked)
    #expect(desk.policy.isCurtainUp)
    desk.pass(0.4, .allowed)
    #expect(!desk.policy.isCurtainUp)
}

@Test func secondTryGoesToASafeApp() {
    var desk = Desk()
    desk.pass(3.5, .blocked)
    #expect(desk.actions.first == .goBackToLastApp)
    #expect(desk.actions.dropFirst().allSatisfy { $0 == .goBackToFallback } && desk.actions.count >= 3)
}

@Test func buttonRemovesTheCurtainAtOnce() {
    for front in [BlockPolicy.Front.own, .allowed] {
        var desk = Desk()
        desk.pass(5, .blocked)
        desk.policy.leave(now: desk.now)
        desk.pass(0.05, front)
        #expect(!desk.policy.isCurtainUp)
    }
}

@Test func buttonKeepsTheCurtainWhileTheAppIsStillThere() {
    var desk = Desk()
    desk.pass(5, .blocked)
    desk.policy.leave(now: desk.now)
    desk.pass(0.5, .blocked)
    #expect(desk.policy.isCurtainUp)
    desk.pass(0.05, .own)
    #expect(!desk.policy.isCurtainUp)
}

@Test func appThatPushesForwardStaysCoveredWithoutFlicker() {
    var desk = Desk()
    desk.pass(2, .blocked)
    let before = desk.covered
    desk.pass(10) { Int(($0 * 20).rounded()) % 4 == 0 ? .allowed : .blocked }
    #expect(abs(desk.covered - before - 10) < 0.11)
}

@Test func menuBarWindowKeepsTheCurtainBehindIt() {
    var desk = Desk()
    desk.pass(2, .blocked); desk.pass(10, .own)
    #expect(desk.policy.isCurtainUp)
    desk.pass(0.4, .allowed)
    #expect(!desk.policy.isCurtainUp)
}

@Test func openMenuBarWindowAloneDoesNothing() {
    var desk = Desk()
    desk.pass(1, .blocked); desk.pass(5, .own); desk.pass(1, .blocked); desk.pass(1, .allowed)
    #expect(desk.covered == 0)
}

@Test func everyNewAttemptStartsFresh() {
    var desk = Desk()
    desk.pass(3, .blocked); desk.pass(1, .allowed)
    desk.actions = []
    desk.pass(0.6, .blocked)
    #expect(desk.actions == [.goBackToLastApp])
    #expect(!desk.policy.isCurtainUp)
}
