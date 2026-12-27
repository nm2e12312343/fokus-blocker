import Foundation

/// What happened on one day, only counting focus phases.
public struct DayStats: Codable, Equatable, Sendable {
    /// Seconds spent in focus phases while the Mac was awake.
    public var focus: TimeInterval = 0
    /// The part of `focus` with keyboard or mouse input within the last few minutes.
    public var active: TimeInterval = 0
    /// Finished focus phases and finished nonstop blocks.
    public var rounds = 0
    /// How often each blocked app was opened, by app name.
    public var attempts: [String: Int] = [:]

    public init() {}

    public var attemptCount: Int { attempts.values.reduce(0, +) }
    public var attemptsPerHour: Double { focus > 0 ? Double(attemptCount) / (focus / 3600) : 0 }
    /// The app opened most often. Ties are decided by name so the result is stable.
    public var topAttempt: (name: String, count: Int)? {
        attempts.max { ($0.value, $1.key) < ($1.value, $0.key) }.map { ($0.key, $0.value) }
    }

    static func + (a: DayStats, b: DayStats) -> DayStats {
        var sum = a
        sum.focus += b.focus
        sum.active += b.active
        sum.rounds += b.rounds
        sum.attempts.merge(b.attempts, uniquingKeysWith: +)
        return sum
    }
}

/// Daily totals, keyed by local date.
public struct History: Codable, Equatable, Sendable {
    /// No input for this long counts as away. Long enough to read a page without scrolling.
    public static let idleLimit: TimeInterval = 5 * 60
    private var days: [String: DayStats] = [:]

    public init() {}

    /// Adds focus time. Gaps over 30 seconds are sleep and do not count.
    public mutating func addTime(_ seconds: TimeInterval, idle: TimeInterval, at date: Date) {
        guard seconds > 0, seconds <= 30 else { return }
        days[Self.key(date), default: DayStats()].focus += seconds
        if idle < Self.idleLimit { days[Self.key(date), default: DayStats()].active += seconds }
    }

    public mutating func addRound(at date: Date) { days[Self.key(date), default: DayStats()].rounds += 1 }

    public mutating func addAttempt(_ app: String, at date: Date) {
        days[Self.key(date), default: DayStats()].attempts[app, default: 0] += 1
    }

    /// The last `count` days up to `date`, oldest first, including empty days.
    public func lastDays(_ count: Int, until date: Date) -> [(date: Date, stats: DayStats)] {
        (0..<count).reversed().compactMap { offset in
            Calendar.current.date(byAdding: .day, value: -offset, to: date).map { ($0, days[Self.key($0)] ?? DayStats()) }
        }
    }

    /// Sum of the last `count` days.
    public func total(_ count: Int, until date: Date) -> DayStats {
        lastDays(count, until: date).map(\.stats).reduce(DayStats(), +)
    }

    private static func key(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

/// Formats a duration as "45 min" or "2 h 05 min".
public func durationText(_ seconds: TimeInterval) -> String {
    let m = Int(seconds) / 60
    return m < 60 ? "\(m) min" : String(format: "%d h %02d min", m / 60, m % 60)
}
