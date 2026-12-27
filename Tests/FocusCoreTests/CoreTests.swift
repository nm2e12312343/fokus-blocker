import Foundation
import Testing
@testable import FocusCore

private let t0 = Date(timeIntervalSince1970: 1_000_000)

/// Runs the session in half-second ticks and collects everything that happened.
private func run(_ s: inout Session, from: TimeInterval, to: TimeInterval) -> [Session.Event] {
    var events: [Session.Event] = []
    var t = from
    while t < to { t += 0.5; if let e = s.tick(t0 + t) { events.append(e) } }
    return events
}

@Test func startsInFocusWithFullTime() {
    let s = Session(plan: .short, start: t0)
    #expect(s.phase == .focus)
    #expect(s.remaining(t0) == 25 * 60)
    #expect(Plan.long == .pomodoro(focus: 50 * 60, rest: 10 * 60))
}

@Test func alternatesBetweenFocusAndBreak() {
    var s = Session(plan: .short, start: t0)
    #expect(run(&s, from: 0, to: 25 * 60) == [.phaseChanged])
    #expect(s.phase == .rest && s.completedFocusPhases == 1)
    #expect(s.remaining(t0 + 25 * 60) == 5 * 60)
    #expect(run(&s, from: 25 * 60, to: 30 * 60) == [.phaseChanged])
    #expect(s.phase == .focus && s.completedFocusPhases == 1)
}

@Test func sleepPausesPomodoro() {
    var s = Session(plan: .short, start: t0)
    _ = run(&s, from: 0, to: 600)
    #expect(s.tick(t0 + 600 + 8 * 3600) == nil)
    #expect(s.remaining(t0 + 600 + 8 * 3600) == 900)
    #expect(s.completedFocusPhases == 0)
}

@Test func clockSetBackDoesNotExtend() {
    for plan in [Plan.short, .hours(1)] {
        var s = Session(plan: plan, start: t0)
        let before = s.remaining(t0)
        _ = run(&s, from: 0, to: 600)
        _ = s.tick(t0 - 3000)
        #expect(s.remaining(t0 - 3000) == before - 600)
    }
}

@Test func hoursRunWithoutBreaksThenFinish() {
    var s = Session(plan: .hours(2), start: t0)
    #expect(s.end == t0 + 7200)
    #expect(run(&s, from: 0, to: 7199) == [])
    #expect(s.phase == .focus)
    #expect(s.tick(t0 + 7200) == .finished)
}

@Test func hoursKeepTheirEndTimeAcrossSleep() {
    var s = Session(plan: .hours(2), start: t0)
    _ = run(&s, from: 0, to: 600)
    #expect(s.tick(t0 + 3600) == nil)
    #expect(s.remaining(t0 + 3600) == 3600)
    #expect(s.tick(t0 + 9000) == .finished)
}

@Test func savedSessionsResume() throws {
    var block = Session(plan: .hours(2), start: t0)
    _ = block.tick(t0 + 10)
    let saved = try JSONDecoder().decode(Session.self, from: JSONEncoder().encode(block))
    #expect(saved.end == block.end && saved.plan == .hours(2))
    #expect(saved.canResume(t0 + 7000))
    #expect(!saved.canResume(t0 + 7200))

    var pomodoro = Session(plan: .short, start: t0)
    _ = pomodoro.tick(t0 + 10)
    #expect(pomodoro.canResume(t0 + 60))
    #expect(!pomodoro.canResume(t0 + 3600))
}

@Test func phaseLengthFollowsPhase() {
    var s = Session(plan: .short, start: t0)
    #expect(s.phaseLength == 1500)
    _ = run(&s, from: 0, to: 1500)
    #expect(s.phaseLength == 300)
}

@Test func formatsTime() {
    #expect(timeText(1500) == "25:00")
    #expect(timeText(59.2) == "1:00")
    #expect(timeText(0.4) == "0:01")
    #expect(timeText(-3) == "0:00")
    #expect(timeText(3600) == "1:00:00")
    #expect(timeText(7325) == "2:02:05")
}

@Test func allowsOnlyListedAndFixedApps() {
    let list = AllowList(apps: [AllowedApp(id: "com.apple.Preview", name: "Preview")])
    #expect(list.allows("com.apple.Preview"))
    #expect(list.allows("com.anthropic.claudefordesktop"))
    #expect(list.allows("com.apple.finder"))
    #expect(!list.allows("com.brave.Browser"))
    #expect(!list.allows(nil))
}

@Test func listSkipsDuplicatesAndFixedApps() {
    var list = AllowList(apps: [])
    list.add(AllowedApp(id: "a", name: "A"))
    list.add(AllowedApp(id: "a", name: "A"))
    list.add(AllowedApp(id: "com.apple.finder", name: "Finder"))
    #expect(list.apps.map(\.id) == ["a"])
    list.remove("a")
    #expect(!list.allows("a"))
}
