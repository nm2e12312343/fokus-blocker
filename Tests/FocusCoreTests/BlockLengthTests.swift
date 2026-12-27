import Foundation
import Testing
@testable import FocusCore

private let noon = Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 12))!

@Test(arguments: [("2", 120), ("1.5", 90), ("1,5", 90), ("1:30", 90), ("2 h", 120), ("2h", 120), ("1 h 30 min", 90),
                  ("1h30", 90), ("90", 90), ("90 min", 90), ("45m", 45), ("12", 720), ("0.5 hours", 30)])
func readsDurations(text: String, minutes: Double) {
    #expect(BlockLength.parseDuration(text) == minutes * 60)
}

@Test(arguments: ["", "0", "abc", "13 h", "12:01", "1:75", "-2", "800"])
func rejectsDurations(text: String) { #expect(BlockLength.parseDuration(text) == nil) }

@Test(arguments: [("14:30", 150), ("14.30", 150), ("1430", 150), ("14", 120), ("2:30 pm", 150), ("2:30\u{202F}PM", 150),
                  ("0:00", 720), ("12:01", 1), ("930pm", 570)])
func readsEndTimes(text: String, minutes: Double) {
    #expect(BlockLength.parseEnd(text, now: noon, twelveHour: false) == minutes * 60)
}

@Test(arguments: ["", "12:00", "11:30", "9:00", "25:00", "14:75", "14:3", "abc", "14 pm"])
func rejectsEndTimes(text: String) { #expect(BlockLength.parseEnd(text, now: noon, twelveHour: false) == nil) }

@Test func twelveHourClockTakesTheNextMatch() {
    #expect(BlockLength.parseEnd("2:30", now: noon, twelveHour: true) == 9000.0)
    #expect(BlockLength.parseEnd("2:30 am", now: noon, twelveHour: true) == nil)
    #expect(BlockLength.parseEnd("14:30", now: noon, twelveHour: true) == 9000.0)
}

@Test func endTimeWorksAcrossMidnight() {
    #expect(BlockLength.parseEnd("1:00", now: noon + 11 * 3600, twelveHour: false) == 7200.0)
}

@Test func formatsLengthsThatCanBeReadBack() {
    for (minutes, text) in [(45.0, "45 min"), (120, "2 h"), (90, "1 h 30 min"), (65, "1 h 5 min")] {
        #expect(BlockLength.format(minutes * 60) == text)
        #expect(BlockLength.parseDuration(text) == minutes * 60)
    }
    #expect(BlockLength.format(119.5 * 60) == "2 h")
}
