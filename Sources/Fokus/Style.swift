import AppKit
import SwiftUI

/// Time of day in the user's own format.
func clock(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

extension Color {
    /// Selected part of a segmented control: white in light mode, light gray in dark mode.
    static let selected = Color(nsColor: NSColor(name: nil) { appearance in
        NSColor(white: 1, alpha: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? 0.22 : 1)
    })
    /// Text on a tinted blue button. Slightly darker or lighter than the system blue, so it stays readable.
    static let blueLabel = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(srgbRed: 0.45, green: 0.74, blue: 1, alpha: 1)
            : NSColor(srgbRed: 0, green: 0.35, blue: 0.82, alpha: 1)
    })
}

/// Look of a round button, like in the Timer app on iPhone.
struct RoundLabel: View {
    static let size: CGFloat = 68
    let title: String
    var isBlue = false
    var isPressed = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Text(title).font(.system(size: 14, weight: .medium)).multilineTextAlignment(.center)
            .foregroundStyle(!isEnabled ? AnyShapeStyle(.tertiary) : isBlue ? AnyShapeStyle(Color.blueLabel) : AnyShapeStyle(.primary))
            .frame(width: Self.size, height: Self.size)
            .background(isBlue && isEnabled ? AnyShapeStyle(.blue.opacity(0.24)) : AnyShapeStyle(.quaternary), in: Circle())
            .opacity(isPressed ? 0.6 : 1)
            .contentShape(Circle())
    }
}

struct RoundButton: View {
    let title: String
    var isBlue = false
    let action: () -> Void

    private struct Style: ButtonStyle {
        let title: String
        let isBlue: Bool
        func makeBody(configuration: Configuration) -> some View {
            RoundLabel(title: title, isBlue: isBlue, isPressed: configuration.isPressed)
        }
    }
    var body: some View { Button(title, action: action).buttonStyle(Style(title: title, isBlue: isBlue)) }
}

/// Small round button with a symbol.
struct SymbolButton: View {
    let symbol: String
    let label: String
    var isFilled = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: isFilled ? 12 : 15, weight: isFilled ? .semibold : .regular))
                .foregroundStyle(isFilled ? .primary : .secondary)
                .frame(width: 28, height: 28)
                .background(isFilled ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain).help(label).accessibilityLabel(label)
    }
}

/// Capsule with a few choices, like the segmented controls in Apple's current design.
struct Segments<Value: Hashable>: View {
    static var height: CGFloat { 32 }
    let options: [(label: String, value: Value)]
    @Binding var selection: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let isSelected = option.value == selection
                Button { selection = option.value } label: {
                    Text(option.label).fontWeight(isSelected ? .semibold : .regular)
                        .frame(maxWidth: .infinity).frame(height: Self.height - 6).contentShape(Capsule())
                }
                .buttonStyle(.plain).accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .background {
            GeometryReader { space in
                let width = space.size.width / CGFloat(options.count)
                Capsule().fill(Color.selected).frame(width: width)
                    .offset(x: width * CGFloat(options.firstIndex { $0.value == selection } ?? 0))
                    .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: selection)
            }
        }
        .padding(3).background(.quinary, in: Capsule())
    }
}

/// Title with a back button, for the pages behind the timer.
struct PageHeader: View {
    let title: String
    let back: () -> Void
    var body: some View {
        Text(title).font(.headline).frame(maxWidth: .infinity).frame(height: 28)
            .overlay(alignment: .leading) { SymbolButton(symbol: "chevron.left", label: "Back", isFilled: true, action: back) }
    }
}

/// Rows in a rounded box, like in System Settings.
struct RowGroup<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .padding(.horizontal, 12)
            .background(.quinary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct Row<Content: View>: View {
    var isLast = false
    @ViewBuilder let content: Content
    var body: some View {
        HStack(spacing: 10) { content }.frame(minHeight: 38)
        if !isLast { Divider() }
    }
}
