import Foundation
import Testing
@testable import FocusCore

private let noon = Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 12))!
private func daysAgo(_ n: Int) -> Date { Calendar.current.date(byAdding: .day, value: -n, to: noon)! }

@Test func separatesActiveFromFocusTime() {
    var h = History()
    h.addTime(10, idle: 0, at: noon)
    h.addTime(10, idle: 299, at: noon)
    h.addTime(10, idle: 300, at: noon)
    #expect(h.total(1, until: noon).focus == 30)
    #expect(h.total(1, until: noon).active == 20)
}

@Test func ignoresSleepAndClockChanges() {
    var h = History()
    h.addTime(3600, idle: 0, at: noon)
    h.addTime(-5, idle: 0, at: noon)
    #expect(h == History())
}

@Test func sumsAttemptsPerApp() {
    var h = History()
    h.addAttempt("Mail", at: noon)
    h.addAttempt("Safari", at: noon)
    h.addAttempt("Safari", at: daysAgo(1))
    for _ in 0..<180 { h.addTime(10, idle: 0, at: noon) }
    let today = h.total(1, until: noon), week = h.total(7, until: noon)
    #expect(today.attemptCount == 2 && today.attemptsPerHour == 4)
    #expect(week.attemptCount == 3)
    #expect(week.topAttempt?.name == "Safari" && week.topAttempt?.count == 2)
    #expect(DayStats().topAttempt == nil && DayStats().attemptsPerHour == 0)
}

@Test func weekCoversExactlySevenDays() {
    var h = History()
    h.addRound(at: noon)
    h.addRound(at: daysAgo(6))
    h.addRound(at: daysAgo(7))
    #expect(h.total(7, until: noon).rounds == 2)
    #expect(h.lastDays(7, until: noon).map(\.stats.rounds) == [1, 0, 0, 0, 0, 0, 1])
}

@Test func historySurvivesSaving() throws {
    var h = History()
    h.addTime(10, idle: 0, at: noon)
    h.addAttempt("Mail", at: noon)
    #expect(try JSONDecoder().decode(History.self, from: JSONEncoder().encode(h)) == h)
}

@Test func formatsDurations() {
    #expect(durationText(0) == "0 min")
    #expect(durationText(59 * 60 + 59) == "59 min")
    #expect(durationText(2 * 3600 + 5 * 60) == "2 h 05 min")
}
