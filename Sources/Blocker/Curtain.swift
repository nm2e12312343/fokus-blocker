import AppKit
import SwiftUI

/// Covers all screens when a blocked app cannot be hidden.
@MainActor
final class Curtain {
    private let goBack: @MainActor () -> Void
    private var windows: [NSPanel] = []
    var isVisible: Bool { !windows.isEmpty }

    init(goBack: @escaping @MainActor () -> Void) { self.goBack = goBack }

    /// Shows or removes the curtain.
    func show(_ on: Bool) {
        guard on != isVisible else { return }
        if on {
            windows = NSScreen.screens.map(makePanel)
        } else {
            windows.forEach { $0.orderOut(nil) }
            windows = []
        }
    }

    /// Builds a screen-filling window that also sits above full-screen apps.
    private func makePanel(_ screen: NSScreen) -> NSPanel {
        let panel = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        // Just below the menu bar, so the session can always be ended there.
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue - 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: CurtainView(goBack: goBack))
        panel.setFrame(screen.frame, display: true)
        panel.orderFrontRegardless()
        return panel
    }
}

private struct CurtainView: View {
    let goBack: @MainActor () -> Void
    var body: some View {
        VStack(spacing: 16) {
            Text("This app is blocked right now").font(.largeTitle.weight(.semibold))
            Text("You can end the session from the menu bar.").foregroundStyle(.secondary)
            Button("Back to work", action: goBack).controlSize(.large).buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
