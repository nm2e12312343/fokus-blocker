import FocusCore
import SwiftUI

/// Choose a mode and start.
struct SetupView: View {
    @ObservedObject var model: FocusModel

    var body: some View {
        VStack(spacing: 0) {
            Segments(options: [("25/5", .short), ("50/10", .long), ("Nonstop", .hours)], selection: $model.mode)
            Group {
                switch model.mode {
                case .short: rounds(focus: 25, rest: 5)
                case .long: rounds(focus: 50, rest: 10)
                case .hours: BlockFields(model: model)
                }
            }
            .frame(height: FocusView.timeHeight)
            HStack(spacing: 4) {
                RoundButton(title: "Apps") { model.page = .apps }
                Spacer()
                SymbolButton(symbol: "chart.bar", label: "Statistics") { model.page = .stats }
                SymbolButton(symbol: "gearshape", label: "Settings") { model.page = .settings }
                Spacer()
                RoundButton(title: "Start", isBlue: true) { model.selectedPlan.map(model.start) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.selectedPlan == nil)
            }
        }
    }

    private func rounds(focus: Int, rest: Int) -> some View {
        VStack(spacing: 2) {
            BigTime(text: "\(focus):00")
            TimelineView(.everyMinute) { _ in
                Text("\(rest) min break at \(clock(Date() + Double(focus) * 60))").foregroundStyle(.secondary)
            }
        }
    }
}

/// The large thin time, as in Apple's timer.
struct BigTime: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 64, weight: .thin)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
    }
}

/// Length and end time of a nonstop block. Typing in one updates the other.
private struct BlockFields: View {
    @ObservedObject var model: FocusModel

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                SymbolButton(symbol: "minus", label: "30 minutes less", isFilled: true) { model.step(-1) }
                field("Length", .duration, font: .system(size: 34, weight: .light)).frame(height: 50)
                SymbolButton(symbol: "plus", label: "30 minutes more", isFilled: true) { model.step(1) }
            }
            HStack(spacing: 8) {
                Text("until").foregroundStyle(.secondary)
                field("End time", .end, font: .system(size: 15)).frame(width: 92, height: 28)
            }
            // Always takes its space, so nothing moves while typing.
            Text(model.blockLength() == nil ? "Up to 12 hours, like 1:30 or 90 min" : " ")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func field(_ label: String, _ field: BlockField, font: Font) -> some View {
        TextField(label, text: Binding(get: { model.text(of: field) }, set: { model.type($0, in: field) }))
            .textFieldStyle(.plain).labelsHidden().multilineTextAlignment(.center).font(font.monospacedDigit())
            .padding(.horizontal, 6).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.quinary, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
