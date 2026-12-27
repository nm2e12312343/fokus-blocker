import FocusCore
import SwiftUI

/// Focus time, attempts to leave and the last seven days.
struct StatsView: View {
    @ObservedObject var model: FocusModel
    private var days: Int { model.statsWeek ? 7 : 1 }

    var body: some View {
        let stats = model.history.total(days, until: Date())
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 4) {
                HeaderButton(symbol: "chevron.left", label: "Back") { model.page = .setup }
                Text("Statistics").font(.title2.weight(.bold))
            }
            Picker("Period", selection: $model.statsWeek) {
                Text("Today").tag(false)
                Text("Last 7 days").tag(true)
            }
            .pickerStyle(.segmented).labelsHidden()
            Card {
                Text("Active focus time").font(.subheadline).foregroundStyle(.secondary)
                Text(durationText(stats.active)).font(.system(size: 30, weight: .semibold).monospacedDigit())
                Text("of \(durationText(stats.focus)) in focus sessions").font(.callout).foregroundStyle(.secondary)
            }
            HStack(alignment: .top, spacing: 8) {
                Card { figure("\(stats.rounds)", "rounds finished") }
                Card { figure("\(stats.attemptCount)", stats.attemptCount == 1 ? "attempt to leave" : "attempts to leave") }
            }
            if let top = stats.topAttempt {
                Text("Most tried: \(top.name) (\(top.count)×), \(stats.attemptsPerHour.formatted(.number.precision(.fractionLength(1)))) attempts per hour")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if model.statsWeek { WeekChart(days: model.history.lastDays(7, until: Date())) }
            Text("Active means keyboard or mouse input within 5 minutes.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 22, weight: .semibold).monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// One bar per day for the active focus time.
private struct WeekChart: View {
    private let english = Locale(identifier: "en_US")
    let days: [(date: Date, stats: DayStats)]

    var body: some View {
        let longest = max(days.map(\.stats.active).max() ?? 0, 1)
        Card {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(days, id: \.date) { day in
                    VStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(day.stats.active > 0 ? AnyShapeStyle(Color.focusTint) : AnyShapeStyle(.quaternary))
                            .frame(height: max(3, 64 * day.stats.active / longest))
                        Text(day.date.formatted(.dateTime.weekday(.abbreviated).locale(english))).font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .help(durationText(day.stats.active))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide).locale(english)))
                    .accessibilityValue(durationText(day.stats.active))
                }
            }
            .frame(height: 84, alignment: .bottom)
        }
    }
}
