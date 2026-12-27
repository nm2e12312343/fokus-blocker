import AppKit
import SwiftUI

/// Covers all screens when a blocked app cannot be hidden.
@MainActor
final class Curtain {
    private let goBack: @MainActor () -> Void
    private let frames: @MainActor () -> [NSRect]
    private(set) var windows: [NSPanel] = []
    private var observer: NSObjectProtocol?
    var isVisible: Bool { !windows.isEmpty }

    /// `frames` are the areas to cover. Tests move them off screen.
    init(goBack: @escaping @MainActor () -> Void,
         frames: @escaping @MainActor () -> [NSRect] = { NSScreen.screens.map(\.frame) }) {
        self.goBack = goBack
        self.frames = frames
    }

    /// Shows or removes the curtain.
    func show(_ on: Bool) {
        guard on != isVisible else { return }
        if on {
            windows = frames().map(makePanel)
            // A display that is connected meanwhile gets covered too.
            observer = NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.show(false); self?.show(true) }
            }
        } else {
            observer.map(NotificationCenter.default.removeObserver)
            observer = nil
            windows.forEach { $0.orderOut(nil) }
            windows = []
        }
    }

    /// Builds a window that also sits above full-screen apps. A click on it takes the front from the blocked app.
    private func makePanel(_ frame: NSRect) -> NSPanel {
        let panel = CurtainPanel(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        // Just below the menu bar, so the session can always be ended there.
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue - 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.contentView = CurtainHost(rootView: CurtainView(goBack: goBack))
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
        return panel
    }
}

/// Borderless windows normally refuse keyboard focus.
private final class CurtainPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Lets the very first click reach the button while another app is in front.
private final class CurtainHost: NSHostingView<CurtainView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private struct CurtainView: View {
    let goBack: @MainActor () -> Void
    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "lock.fill").font(.system(size: 34, weight: .light)).foregroundStyle(.secondary).frame(height: 44)
            Text("This app is blocked").font(.system(size: 34, weight: .light)).frame(height: 44).padding(.top, 10)
            Text("You can end the session in the menu bar.").font(.system(size: 15)).foregroundStyle(.secondary)
                .frame(height: 20).padding(.top, 4)
            Button(action: goBack) {
                Text("Back to Work").font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                    .frame(width: 160, height: Self.buttonHeight).background(.blue, in: Capsule()).contentShape(Capsule())
            }
            .buttonStyle(.plain).keyboardShortcut(.defaultAction).padding(.top, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    static let buttonHeight: CGFloat = 42
}
