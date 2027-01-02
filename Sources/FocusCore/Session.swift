import Foundation

public enum Phase: String, Codable, Sendable { case focus, rest }

/// What a session does: alternate focus and breaks until stopped, or block once for a fixed time.
public enum Plan: Codable, Equatable, Sendable {
    case pomodoro(focus: TimeInterval, rest: TimeInterval)
    case block(TimeInterval)

    public static let short = Plan.pomodoro(focus: 25 * 60, rest: 5 * 60)
    public static let long = Plan.pomodoro(focus: 50 * 60, rest: 10 * 60)
    public static func hours(_ hours: Double) -> Plan { .block(hours * 3600) }

    var focusLength: TimeInterval {
        switch self {
        case .pomodoro(let focus, _): focus
        case .block(let length): length
        }
    }
}

/// A running session.
public struct Session: Codable, Sendable {
    public enum Event: Sendable { case phaseChanged, finished, pauseEnded }

    public let plan: Plan
    public private(set) var phase = Phase.focus
    public private(set) var completedFocusPhases = 0
    /// When the current phase ends.
    public private(set) var end: Date
    private var lastTick: Date
    /// When a pause ends by itself. Nil while the time runs.
    public private(set) var pauseEnd: Date?
    public static let longestPause: TimeInterval = 5 * 60
    public var isPaused: Bool { pauseEnd != nil }

    public init(plan: Plan, start: Date) {
        self.plan = plan
        end = start + plan.focusLength
        lastTick = start
    }

    /// Full length of the current phase in seconds.
    public var phaseLength: TimeInterval {
        if case .pomodoro(_, let rest) = plan, phase == .rest { return rest }
        return plan.focusLength
    }

    /// Stops the time during focus, for at most 5 minutes.
    public mutating func pause(_ now: Date) {
        guard phase == .focus, !isPaused else { return }
        lastTick = now
        pauseEnd = now + Self.longestPause
    }

    /// Lets the time run again. The end moves back by the length of the pause.
    public mutating func resume(_ now: Date) {
        guard isPaused else { return }
        end += now.timeIntervalSince(lastTick)
        lastTick = now
        pauseEnd = nil
    }

    /// Starts the current round or break from the beginning. A nonstop block keeps its end time.
    public mutating func restartPhase(_ now: Date) {
        guard case .pomodoro = plan else { return }
        pauseEnd = nil
        lastTick = now
        end = now + phaseLength
    }

    /// Whether there was a break that could be taken again.
    public var canRepeatBreak: Bool { phase == .focus && completedFocusPhases > 0 }

    /// Goes back to the last break, for anyone who worked through it. The round stays the same.
    public mutating func repeatBreak(_ now: Date) {
        guard canRepeatBreak else { return }
        phase = .rest
        restartPhase(now)
    }

    /// Whether a session saved before a crash or force quit should continue.
    /// A fixed block continues until its end time, Pomodoro and pauses only within 30 minutes.
    public func canResume(_ now: Date) -> Bool {
        if case .block = plan, !isPaused { return now < end }
        return now.timeIntervalSince(lastTick) < 30 * 60
    }

    /// Seconds left in the current phase.
    public func remaining(_ now: Date) -> TimeInterval { max(0, end.timeIntervalSince(now)) }

    /// Advances the clock and reports a phase change or the end of the session.
    /// Pomodoro time stops while the Mac sleeps. A fixed block keeps its end time.
    /// Setting the clock back never makes either of them longer.
    public mutating func tick(_ now: Date) -> Event? {
        let gap = now.timeIntervalSince(lastTick)
        lastTick = now
        if let pauseEnd {
            end += gap
            // Setting the clock back does not make the pause longer.
            if gap < 0 { self.pauseEnd = pauseEnd + gap }
            guard now >= pauseEnd else { return nil }
            self.pauseEnd = nil
            return .pauseEnded
        }
        if case .pomodoro = plan, gap > 30 { end += gap }
        if gap < 0 { end += gap }
        guard now >= end else { return nil }
        guard case .pomodoro(let focus, let rest) = plan else { return .finished }
        if phase == .focus { completedFocusPhases += 1 }
        phase = phase == .focus ? .rest : .focus
        end = now + (phase == .focus ? focus : rest)
        return .phaseChanged
    }
}

/// Formats seconds as m:ss or h:mm:ss, rounded up so 0:00 only shows at the very end.
public func timeText(_ seconds: TimeInterval) -> String {
    let s = Int(max(0, seconds).rounded(.up))
    return s >= 3600
        ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
        : String(format: "%d:%02d", s / 60, s % 60)
}
