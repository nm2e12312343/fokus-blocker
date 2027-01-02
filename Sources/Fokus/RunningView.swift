import FocusCore
import SwiftUI

/// The running session: time left, a bar that empties, and what comes next.
struct RunningView: View {
    let session: Session
    let now: Date
    let openBreaks: Bool
    let holdSeconds: Int
    let showApps: () -> Void
    let togglePause: () -> Void
    let restart: () -> Void
    let repeatBreak: () -> Void
    let stop: () -> Void

    private var isFocus: Bool { session.phase == .focus }
    private var isBlock: Bool { if case .block = session.plan { true } else { false } }

    var body: some View {
        VStack(spacing: 0) {
            Text(title).font(.headline).frame(height: 32)
            VStack(spacing: 2) {
                BigTime(text: timeText(session.remaining(now)))
                Text(next).foregroundStyle(.secondary)
                Capsule().fill(.quaternary).frame(height: 5)
                    .overlay(alignment: .leading) {
                        GeometryReader { space in
                            Capsule().fill(isFocus && !session.isPaused ? AnyShapeStyle(.blue) : AnyShapeStyle(.secondary))
                                .frame(width: space.size.width * min(max(session.remaining(now) / session.phaseLength, 0), 1))
                        }
                    }
                    .padding(.top, 14).accessibilityHidden(true)
            }
            .padding(.bottom, 8).frame(height: FocusView.timeHeight)
            HStack {
                HoldButton(seconds: holdSeconds, action: stop)
                Spacer()
                HStack(spacing: 4) {
                    SymbolButton(symbol: "square.grid.2x2", label: "Allowed apps", action: showApps)
                    if !isBlock {
                        SymbolButton(symbol: "arrow.counterclockwise",
                                     label: isFocus ? "Restart this round" : "Restart the break", action: restart)
                    }
                    if session.canRepeatBreak {
                        SymbolButton(symbol: "cup.and.saucer", label: "Take the last break again", action: repeatBreak)
                    }
                }
                Spacer()
                RoundButton(title: session.isPaused ? "Resume" : "Pause", isBlue: session.isPaused, action: togglePause)
                    .disabled(!isFocus)
            }
        }
    }

    private var title: String {
        if session.isPaused { return openBreaks ? "Paused, all apps open" : "Paused" }
        guard isFocus else { return openBreaks ? "Break" : "Break, apps stay blocked" }
        return isBlock ? "Focus" : "Focus, round \(session.completedFocusPhases + 1)"
    }

    private var next: String {
        if let pauseEnd = session.pauseEnd { return "Continues at \(clock(pauseEnd))" }
        let end = clock(session.end)
        if isBlock { return "Ends at \(end)" }
        return isFocus ? "Break at \(end)" : "Focus again at \(end)"
    }
}

/// Replaces `@State`, whose macro is missing from the Command Line Tools without full Xcode.
private final class HoldState: ObservableObject {
    @Published var isHolding = false
}

/// Round button that only fires after being held. A blue ring shows the progress.
private struct HoldButton: View {
    let seconds: Int
    let action: () -> Void
    @StateObject private var state = HoldState()

    var body: some View {
        RoundLabel(title: "Hold\nto End")
            .overlay {
                Circle().inset(by: 1.5).trim(from: 0, to: state.isHolding ? 1 : 0)
                    .stroke(.blue, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(state.isHolding ? .linear(duration: Double(seconds)) : .easeOut(duration: 0.2),
                               value: state.isHolding)
            }
            .onLongPressGesture(minimumDuration: Double(seconds), maximumDistance: 60,
                                perform: action, onPressingChanged: { state.isHolding = $0 })
            .help("Hold for \(seconds) seconds")
            .accessibilityLabel("End session")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, action)
    }
}
