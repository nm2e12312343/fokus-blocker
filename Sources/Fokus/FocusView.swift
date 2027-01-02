import FocusCore
import SwiftUI

/// Content of the menu bar window. It has no background of its own, so macOS shows its glass.
struct FocusView: View {
    static let width: CGFloat = 300
    /// The timer keeps its height, so the round buttons never move.
    static let timeHeight: CGFloat = 152
    @ObservedObject var model: FocusModel

    var body: some View {
        Group {
            switch (model.page, model.session) {
            case (.apps, _): AppsView(model: model)
            case (_, let session?):
                RunningView(session: session, now: session.end - model.remaining, openBreaks: model.openBreaks,
                            holdSeconds: model.holdSeconds, showApps: { model.page = .apps }, togglePause: model.togglePause,
                            restart: model.restartPhase, repeatBreak: model.repeatBreak, stop: model.stop)
            case (.settings, nil): SettingsView(model: model)
            case (.stats, nil): StatsView(model: model)
            case (.setup, nil): SetupView(model: model)
            }
        }
        .padding(16)
        .frame(width: Self.width)
        .tint(.blue)
    }
}
