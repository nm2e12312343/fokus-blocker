import AppKit
import FocusCore
import SwiftUI

extension Color {
    static let focusTint = Color(red: 0.15, green: 0.42, blue: 0.90)
    static let breakTint = Color.gray
    /// Blue that stays readable as text on both backgrounds.
    static let focusText = adaptive(light: NSColor(srgbRed: 0.10, green: 0.34, blue: 0.78, alpha: 1),
                                    dark: NSColor(srgbRed: 0.48, green: 0.68, blue: 1, alpha: 1))
    /// Neutral gray instead of the see-through material that picks up wallpaper colors.
    static let panel = adaptive(light: NSColor(white: 0.93, alpha: 1), dark: NSColor(white: 0.17, alpha: 1))

    private static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light })
    }
}

/// Time of day in the user's own format.
func clock(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

/// Content of the menu bar window: setup, settings, statistics or the running session.
struct FocusView: View {
    @ObservedObject var model: FocusModel

    var body: some View {
        Group {
            if let session = model.session {
                RunningView(session: session, remaining: model.remaining, openBreaks: model.openBreaks,
                            holdSeconds: model.holdSeconds, stop: model.stop)
            } else if model.page == .settings {
                SettingsView(model: model)
            } else if model.page == .stats {
                StatsView(model: model)
            } else {
                SetupView(model: model)
            }
        }
        .padding(16)
        .frame(width: 320)
        .tint(.focusTint)
        .background(Color.panel.ignoresSafeArea())
    }
}

/// Rounded background that groups related rows.
struct Card<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 9) { content }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }
}

struct HeaderButton: View {
    let symbol: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 14, weight: .medium))
                .frame(width: 26, height: 26).contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(.secondary)
        .help(label).accessibilityLabel(label)
    }
}
