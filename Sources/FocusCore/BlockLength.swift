import Foundation

/// Reads what the user typed as the length or end time of a nonstop block.
public enum BlockLength {
    public static let longest: TimeInterval = 12 * 3600

    /// Understands "2", "1.5", "1,5", "1:30", "2 h", "1 h 30 min", "90 min".
    /// A plain number up to 12 means hours, a larger one minutes.
    public static func parseDuration(_ text: String) -> TimeInterval? {
        let t = clean(text).replacing(",", with: ".")
        var seconds: Double?
        if let m = t.wholeMatch(of: #/(\d+(?:\.\d+)?)/#), let n = Double(m.1) {
            seconds = n <= 12 ? n * 3600 : n * 60
        } else if let m = t.wholeMatch(of: #/(\d+):([0-5]\d)/#), let h = Double(m.1), let min = Double(m.2) {
            seconds = h * 3600 + min * 60
        } else if let m = t.wholeMatch(of: #/(\d+)(?:m|min|mins|minutes?)/#), let min = Double(m.1) {
            seconds = min * 60
        } else if let m = t.wholeMatch(of: #/(\d+(?:\.\d+)?)(?:h|hrs?|hours?)(?:(\d+)(?:m|min|mins|minutes?)?)?/#),
                  let h = Double(m.1) {
            seconds = h * 3600 + (m.2.flatMap { Double($0) } ?? 0) * 60
        }
        return seconds.flatMap(valid)
    }

    /// Understands "14:30", "14.30", "1430", "14", "2:30 pm" and returns the time from now until then.
    /// With `twelveHour`, a time without am or pm means whichever comes next.
    public static func parseEnd(_ text: String, now: Date, twelveHour: Bool) -> TimeInterval? {
        guard let m = clean(text).wholeMatch(of: #/(\d{1,2})(?:[:.]?([0-5]\d))?(am|pm|a|p)?/#),
              var hour = Int(m.1), hour < 24 else { return nil }
        let minute = m.2.flatMap { Int($0) } ?? 0
        if let half = m.3 {
            guard (1...12).contains(hour) else { return nil }
            hour = hour % 12 + (half.hasPrefix("p") ? 12 : 0)
        }
        let either = twelveHour && m.3 == nil && (1...12).contains(hour)
        let hours = either ? [hour % 12, hour % 12 + 12] : [hour]
        return hours.compactMap { h in
            Calendar.current.nextDate(after: now, matching: DateComponents(hour: h, minute: minute, second: 0),
                                      matchingPolicy: .nextTime)?.timeIntervalSince(now)
        }.min().flatMap(valid)
    }

    /// Formats a length as "45 min", "2 h" or "1 h 30 min", rounded up to full minutes.
    public static func format(_ seconds: TimeInterval) -> String {
        let m = Int((seconds / 60).rounded(.up))
        if m < 60 { return "\(m) min" }
        return m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min"
    }

    private static func clean(_ text: String) -> String { text.lowercased().filter { !$0.isWhitespace } }
    private static func valid(_ seconds: TimeInterval) -> TimeInterval? {
        seconds > 0 && seconds <= longest ? seconds : nil
    }
}
