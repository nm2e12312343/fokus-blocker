import FocusCore
import SwiftUI

/// Focus time, attempts to leave and the last seven days.
struct StatsView: View {
    @ObservedObject var model: FocusModel

    var body: some View {
        let stats = model.history.total(model.statsWeek ? 7 : 1, until: Date())
        VStack(spacing: 14) {
            PageHeader(title: "Statistics") { model.page = .setup }
            Segments(options: [("Today", false), ("7 Days", true)], selection: $model.statsWeek)
            VStack(spacing: 0) {
                Text(durationText(stats.active)).font(.system(size: 40, weight: .light)).monospacedDigit()
                Text(stats.focus > 0 ? "active of \(durationText(stats.focus)) focus time" : "No focus time yet")
                    .foregroundStyle(.secondary)
            }
            if model.history.total(7, until: Date()).focus > 0 {
                WeekChart(days: model.history.lastDays(7, until: Date()), onlyToday: !model.statsWeek)
                RowGroup {
                    row("Rounds finished", "\(stats.rounds)")
                    row("Attempts to leave", "\(stats.attemptCount)", isLast: stats.topAttempt == nil)
                    if let top = stats.topAttempt {
                        row("Attempts per hour", stats.attemptsPerHour.formatted(.number.precision(.fractionLength(1))))
                        row("Most tried", "\(top.name), \(top.count)×", isLast: true)
                    }
                }
                Text("Active means you used the keyboard or mouse within the last 5 minutes.")
                    .font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(_ label: String, _ value: String, isLast: Bool = false) -> some View {
        Row(isLast: isLast) {
            Text(label).frame(maxWidth: .infinity, alignment: .leading)
            Text(value).foregroundStyle(.secondary).monospacedDigit().lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// One bar per day: blue is active time, the gray above it the rest of the focus time.
private struct WeekChart: View {
    private static let height: CGFloat = 80
    private let english = Locale(identifier: "en_US")
    let days: [(date: Date, stats: DayStats)]
    let onlyToday: Bool

    init(days: [(date: Date, stats: DayStats)], onlyToday: Bool) {
        self.days = days
        self.onlyToday = onlyToday
    }

    var body: some View {
        let longest = max(days.map(\.stats.focus).max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: 14) {
            ForEach(days, id: \.date) { day in
                let isToday = day.date == days.last?.date
                VStack(spacing: 6) {
                    VStack(spacing: 0) {
                        Rectangle().fill(.tertiary).frame(height: Self.height * (day.stats.focus - day.stats.active) / longest)
                        Rectangle().fill(.blue).frame(height: Self.height * day.stats.active / longest)
                    }
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
                    .frame(maxWidth: .infinity)
                    .background(alignment: .bottom) { Rectangle().fill(.quaternary).frame(height: 1).offset(y: 1) }
                    Text(day.date.formatted(.dateTime.weekday(.abbreviated).locale(english)))
                        .font(.system(size: 11, weight: isToday ? .semibold : .regular))
                        .foregroundStyle(isToday ? .primary : .secondary)
                }
                .opacity(onlyToday && !isToday ? 0.4 : 1)
                .help("\(durationText(day.stats.active)) active, \(durationText(day.stats.focus)) in focus")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide).locale(english)))
                .accessibilityValue(durationText(day.stats.active))
            }
        }
        .frame(height: Self.height + 22, alignment: .bottom)
    }
}
