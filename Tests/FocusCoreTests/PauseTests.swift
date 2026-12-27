import Foundation
import Testing
@testable import FocusCore

private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

@Test func pauseStopsTheTime() {
    var s = Session(plan: .short, start: start)
    for t in stride(from: 10.0, through: 600, by: 10) { _ = s.tick(start + t) }
    s.pause(start + 600)
    for t in stride(from: 601.0, through: 700, by: 1) { #expect(s.tick(start + t) == nil) }
    #expect(s.isPaused && s.remaining(start + 700) == 900)
    s.resume(start + 700)
    #expect(!s.isPaused && s.end == start + 1600)
    for t in stride(from: 710.0, to: 1600, by: 10) { #expect(s.tick(start + t) == nil) }
    #expect(s.tick(start + 1600) == .phaseChanged)
}

@Test func pausedBlockSurvivesACrashShortlyBeforeItsEnd() {
    var s = Session(plan: .hours(1), start: start)
    _ = s.tick(start + 3540)
    s.pause(start + 3540)
    #expect(s.canResume(start + 3700))
    #expect(!s.canResume(start + 3540 + 1801))
    #expect(s.tick(start + 3700) == nil && s.remaining(start + 3700) == 60)
}

@Test func pauseEndsByItselfAfterFiveMinutes() {
    for plan in [Plan.short, .hours(2)] {
        var s = Session(plan: plan, start: start)
        _ = s.tick(start + 10)
        let left = s.remaining(start + 10)
        s.pause(start + 10)
        #expect(s.tick(start + 309) == nil)
        #expect(s.tick(start + 310) == .pauseEnded)
        #expect(!s.isPaused && s.remaining(start + 310) == left)
    }
}

@Test func sleepingDuringAPauseLosesNoTime() {
    for plan in [Plan.short, .hours(2)] {
        var s = Session(plan: plan, start: start)
        s.pause(start)
        #expect(s.tick(start + 9000) == .pauseEnded)
        #expect(s.remaining(start + 9000) == (plan == .short ? 1500.0 : 7200.0))
    }
}

@Test func settingTheClockBackDoesNotStretchThePause() {
    var s = Session(plan: .short, start: start)
    s.pause(start)
    _ = s.tick(start - 3600)
    #expect(s.tick(start - 3600 + 300) == .pauseEnded)
    #expect(s.remaining(start - 3600 + 300) == 1500.0)
}

@Test func breaksCannotBePaused() {
    var s = Session(plan: .pomodoro(focus: 10, rest: 10), start: start)
    _ = s.tick(start + 10)
    s.pause(start + 11)
    #expect(s.phase == .rest && !s.isPaused)
}

@Test func pauseSurvivesARestartAndOldSessionsStillLoad() throws {
    var s = Session(plan: .short, start: start)
    let old = try JSONEncoder().encode(s)
    #expect(try !JSONDecoder().decode(Session.self, from: old).isPaused)
    s.pause(start)
    #expect(try JSONDecoder().decode(Session.self, from: JSONEncoder().encode(s)).pauseEnd == s.pauseEnd)
}
