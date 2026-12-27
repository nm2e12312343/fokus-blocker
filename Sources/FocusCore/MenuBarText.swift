import Foundation

/// Short remaining time for the menu bar: "24:59" or "1h 40m".
public func menuBarText(_ seconds: TimeInterval) -> String {
    guard seconds > 3600 else { return timeText(seconds) }
    let m = Int((seconds / 60).rounded(.up))
    return "\(m / 60)h \(String(format: "%02d", m % 60))m"
}
