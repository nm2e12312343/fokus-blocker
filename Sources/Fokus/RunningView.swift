import FocusCore
import SwiftUI

/// The running session with a ring for the remaining time.
struct RunningView: View {
    let session: Session
    let remaining: TimeInterval
    let openBreaks: Bool
    let holdSeconds: Int
    let stop: () -> Void

    private var tint: Color { session.phase == .focus ? .focusTint : .breakTint }
    private var time: String { timeText(remaining) }

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle().stroke(.quaternary, lineWidth: 10)
                Circle().trim(from: 0, to: min(1, remaining / session.phaseLength))
                    .stroke(tint, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 4) {
                    Label(session.phase == .focus ? "Focus" : "Break",
                          systemImage: session.phase == .focus ? "lock.fill" : "cup.and.saucer.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(session.phase == .focus ? Color.focusText : .secondary)
                    Text(time).font(.system(size: time.count > 5 ? 34 : 44, weight: .semibold).monospacedDigit())
                }
            }
            .frame(width: 190, height: 190)
            .padding(.top, 6)
            Text(status).font(.callout).foregroundStyle(.secondary)
            HoldButton(seconds: holdSeconds, action: stop)
        }
        .frame(maxWidth: .infinity)
    }

    private var status: String {
        if case .block = session.plan { return "Blocking until \(clock(session.end))" }
        let n = session.completedFocusPhases
        let open = session.phase == .rest && openBreaks
        return "\(n) focus \(n == 1 ? "round" : "rounds") done, \(open ? "everything open" : "blocking")"
    }
}

/// Replaces `@State`, whose macro is missing from the Command Line Tools without full Xcode.
private final class HoldState: ObservableObject {
    @Published var isHolding = false
}

/// Button that only fires after being held for the given time.
private struct HoldButton: View {
    let seconds: Int
    let action: () -> Void
    @StateObject private var state = HoldState()

    var body: some View {
        Text(state.isHolding ? "Keep holding…" : "Hold for \(seconds) seconds to end")
            .frame(maxWidth: .infinity).frame(height: 38)
            .background(alignment: .leading) {
                Rectangle().fill(Color.focusTint.opacity(0.4))
                    .scaleEffect(x: state.isHolding ? 1 : 0, anchor: .leading)
                    .animation(state.isHolding ? .linear(duration: Double(seconds)) : .easeOut(duration: 0.2),
                               value: state.isHolding)
            }
            .background(.quaternary.opacity(0.5))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
            .onLongPressGesture(minimumDuration: Double(seconds), maximumDistance: 60,
                                perform: action, onPressingChanged: { state.isHolding = $0 })
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, action)
    }
}
