import AppKit
import FocusCore
import SwiftUI
import UniformTypeIdentifiers

/// Choose a mode, start, and edit the allowed apps.
struct SetupView: View {
    @ObservedObject var model: FocusModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Fokus").font(.title2.weight(.bold))
                Spacer()
                HeaderButton(symbol: "chart.bar.fill", label: "Statistics") { model.page = .stats }
                HeaderButton(symbol: "gearshape", label: "Settings") { model.page = .settings }
            }
            HStack(spacing: 8) {
                ModeTile(title: "25 / 5", subtitle: "Pomodoro", mode: .short, selection: $model.mode)
                ModeTile(title: "50 / 10", subtitle: "Deep work", mode: .long, selection: $model.mode)
                ModeTile(title: blockTitle, subtitle: model.blockField == .end ? "Until" : "Nonstop", mode: .hours, selection: $model.mode)
            }
            if model.mode == .hours { BlockCard(model: model) }
            Button { model.selectedPlan.map(model.start) } label: { Text("Start focus") }
                .buttonStyle(StartButtonStyle())
                .disabled(model.selectedPlan == nil)
                .opacity(model.selectedPlan == nil ? 0.4 : 1)
            Card {
                Text("Allowed apps").font(.subheadline.weight(.semibold))
                ForEach(AllowList.fixed.filter { appURL($0.id) != nil }) { AppRow(app: $0, remove: nil) }
                ForEach(model.allowList.apps) { app in AppRow(app: app) { model.remove(app.id) } }
                Button("Add app…", action: chooseApps).controlSize(.small)
            }
        }
    }

    private var blockTitle: String {
        guard let length = model.blockLength() else { return "?" }
        return model.blockField == .end ? clock(Date() + length) : BlockLength.format(length)
    }

    /// Opens the file picker and adds the chosen apps to the list.
    private func chooseApps() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Allow"
        NSApp.activate()
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            guard let id = Bundle(url: url)?.bundleIdentifier else { continue }
            model.add(AllowedApp(id: id, name: url.deletingPathExtension().lastPathComponent))
        }
    }
}

/// Two linked fields: type a duration or an end time.
private struct BlockCard: View {
    @ObservedObject var model: FocusModel

    var body: some View {
        Card {
            TimelineView(.everyMinute) { _ in
                HStack(alignment: .bottom, spacing: 10) {
                    field("Duration", .duration)
                    field("Until", .end)
                    Stepper("Duration", onIncrement: { model.step(1) }, onDecrement: { model.step(-1) })
                        .labelsHidden().padding(.bottom, 2)
                }
            }
            if model.blockLength() == nil {
                Text("Enter a time within the next 12 hours.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func field(_ label: String, _ field: BlockField) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            TextField(label, text: Binding(get: { model.text(of: field) }, set: { model.type($0, in: field) }))
                .textFieldStyle(.roundedBorder).labelsHidden()
                .font(.system(size: 15, weight: .medium).monospacedDigit())
        }
    }
}

private struct ModeTile: View {
    let title: String
    let subtitle: String
    let mode: Mode
    @Binding var selection: Mode
    private var isSelected: Bool { selection == mode }

    var body: some View {
        Button { selection = mode } label: {
            VStack(spacing: 2) {
                Text(title).font(.system(size: 17, weight: .semibold).monospacedDigit())
                    .lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 6)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity).frame(height: 56)
            .background(isSelected ? AnyShapeStyle(Color.focusTint.opacity(0.16)) : AnyShapeStyle(.quaternary.opacity(0.5)),
                        in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(isSelected ? Color.focusTint : .clear, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct StartButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            .frame(maxWidth: .infinity).frame(height: 40)
            .background(Color.focusTint.opacity(configuration.isPressed ? 0.75 : 1), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
    }
}

private struct AppRow: View {
    let app: AllowedApp
    let remove: (() -> Void)?

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: icon).resizable().frame(width: 20, height: 20)
            Text(app.name)
            Spacer()
            if let remove {
                Button(action: remove) { Image(systemName: "minus.circle") }
                    .buttonStyle(.borderless).help("Block \(app.name)")
                    .accessibilityLabel("Block \(app.name)")
            } else {
                Text("always").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var icon: NSImage {
        guard let url = appURL(app.id) else {
            return NSImage(systemSymbolName: "questionmark.app", accessibilityDescription: nil) ?? NSImage()
        }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}
