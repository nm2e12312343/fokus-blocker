import AppKit
import FocusCore
import SwiftUI
import UniformTypeIdentifiers

/// The apps that stay open. Editable before a session. During one, a click opens the app.
struct AppsView: View {
    @ObservedObject var model: FocusModel
    private var isLocked: Bool { model.session != nil }

    var body: some View {
        VStack(spacing: 14) {
            PageHeader(title: "Allowed Apps") { model.page = .setup }
            LongList(isLong: model.allowList.apps.count > 7) {
                ForEach(AllowList.fixed.filter { appURL($0.id) != nil }) { app in
                    Row { name(app); if !isLocked { Text("Always").foregroundStyle(.secondary) } }
                }
                ForEach(model.allowList.apps) { app in
                    Row(isLast: isLocked && app.id == model.allowList.apps.last?.id) {
                        name(app)
                        if !isLocked {
                            SymbolButton(symbol: "minus.circle", label: "Remove \(app.name)") { model.remove(app.id) }
                                .padding(.trailing, -6)
                        }
                    }
                }
                if !isLocked {
                    Row(isLast: true) {
                        Button(action: chooseApps) {
                            Text("Add App…").foregroundStyle(Color.blueLabel)
                                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Text(isLocked ? "Click an app to open it. You can change the list after the session."
                          : "Everything else is hidden while you focus.")
                .font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private func name(_ app: AllowedApp) -> some View {
        let label = HStack(spacing: 10) {
            Image(nsImage: appIcon(app.id)).resizable().frame(width: 24, height: 24)
            Text(app.name).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        if isLocked {
            Button { appURL(app.id).map { _ = NSWorkspace.shared.open($0) } } label: { label }
                .buttonStyle(.plain).accessibilityLabel("Open \(app.name)")
        } else {
            label
        }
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

/// Rows that scroll once there are too many for a menu bar window.
private struct LongList<Content: View>: View {
    let isLong: Bool
    @ViewBuilder let content: Content
    var body: some View {
        if isLong {
            ScrollView { RowGroup { content } }.frame(height: 370)
        } else {
            RowGroup { content }
        }
    }
}

/// Icon of an installed app, or a placeholder.
@MainActor
private func appIcon(_ id: String) -> NSImage {
    appURL(id).map { NSWorkspace.shared.icon(forFile: $0.path) }
        ?? NSImage(systemSymbolName: "questionmark.app", accessibilityDescription: nil) ?? NSImage()
}
