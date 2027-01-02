import Foundation
import Testing
@testable import FocusCore

private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

/// Runs the session from one second to another in small steps.
private func run(_ s: inout Session, from: Double, to: Double) {
    for t in stride(from: from, through: to, by: 10) { _ = s.tick(start + t) }
}

@Test func restartGivesTheRoundItsFullLength() {
    var s = Session(plan: .long, start: start)
    run(&s, from: 0, to: 1200)
    s.restartPhase(start + 1200)
    #expect(s.phase == .focus && s.completedFocusPhases == 0 && s.remaining(start + 1200) == 3000)
    run(&s, from: 1210, to: 4190)
    #expect(s.phase == .focus)
    #expect(s.tick(start + 4200) == .phaseChanged)
    #expect(s.completedFocusPhases == 1)
}

@Test func restartGivesTheBreakItsFullLength() {
    var s = Session(plan: .long, start: start)
    run(&s, from: 0, to: 3400)
    #expect(s.phase == .rest && s.remaining(start + 3400) == 200)
    s.restartPhase(start + 3400)
    #expect(s.phase == .rest && s.completedFocusPhases == 1 && s.remaining(start + 3400) == 600)
}

@Test func restartEndsAPause() {
    var s = Session(plan: .short, start: start)
    run(&s, from: 0, to: 600)
    s.pause(start + 600)
    _ = s.tick(start + 620)
    s.restartPhase(start + 620)
    #expect(!s.isPaused && s.remaining(start + 620) == 1500)
}

@Test func restartDoesNotStretchANonstopBlock() {
    var s = Session(plan: .hours(1), start: start)
    _ = s.tick(start + 600)
    s.restartPhase(start + 600)
    #expect(s.end == start + 3600)
}

@Test func missedBreakCanBeTakenAgain() {
    var s = Session(plan: .short, start: start)
    #expect(!s.canRepeatBreak)
    s.repeatBreak(start + 10)
    #expect(s.phase == .focus)
    run(&s, from: 10, to: 2000) // Round 1, break, and some of round 2.
    #expect(s.phase == .focus && s.canRepeatBreak)
    s.repeatBreak(start + 2000)
    #expect(s.phase == .rest && s.remaining(start + 2000) == 300 && s.completedFocusPhases == 1 && !s.canRepeatBreak)
    run(&s, from: 2010, to: 2300)
    #expect(s.phase == .focus && s.completedFocusPhases == 1 && s.remaining(start + 2300) == 1500)
}
