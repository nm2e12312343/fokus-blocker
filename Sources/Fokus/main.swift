import AppKit
import Combine
import FocusCore
import SwiftUI

/// Owns the menu bar item and its window.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    #if DEBUG
    // Development builds never block real apps, only the dummy.
    private let model = FocusModel(testRule: { $0 != "local.fokus.dummy" })
    #else
    private let model = FocusModel()
    #endif
    private let popover = NSPopover()
    private var item: NSStatusItem!
    private var subscription: AnyCancellable?
    private var shownState: String?

    func applicationDidFinishLaunching(_ n: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.imagePosition = .imageLeading
        item.button?.font = .monospacedDigitSystemFont(ofSize: 0, weight: .regular)
        let content = NSHostingController(rootView: FocusView(model: model))
        content.sizingOptions = .preferredContentSize
        popover.contentViewController = content
        popover.behavior = .transient
        subscription = model.objectWillChange.receive(on: RunLoop.main).sink { [weak self] _ in self?.updateItem() }
        updateItem()
        #if DEBUG
        if CommandLine.arguments.contains("--start") { model.start(.hours(1)) }
        #endif
        model.resumeIfNeeded()
        if model.session == nil { DispatchQueue.main.async { self.show() } }
    }

    func applicationWillTerminate(_ n: Notification) { model.prepareForQuit() }

    /// Opening the app again, for example from Spotlight, shows the window.
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool {
        show()
        return false
    }

    @objc private func toggle() { popover.isShown ? popover.performClose(nil) : show() }

    private func show() {
        guard let button = item.button, !popover.isShown else { return }
        if model.session != nil { model.page = .setup }
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    /// Shows symbol and remaining time. Skips redrawing when nothing visible changed.
    private func updateItem() {
        let session = model.session
        let symbol = switch session?.phase {
        case _ where session?.isPaused == true: "pause.fill"
        case .none: "timer"
        case .focus: "lock.fill"
        case .rest: "cup.and.saucer.fill"
        }
        let text = session == nil ? "" : " " + menuBarText(model.remaining)
        guard symbol + text != shownState else { return }
        shownState = symbol + text
        item.button?.title = text
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Fokus")
        item.button?.toolTip = session.map { $0.isPaused ? "Paused" : "\($0.phase == .focus ? "Focus" : "Break") until \(clock($0.end))" } ?? "Fokus"
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
#if DEBUG
if let i = CommandLine.arguments.firstIndex(of: "--render") { renderImages(to: CommandLine.arguments[i + 1]) }
if let i = CommandLine.arguments.firstIndex(of: "--icon") { renderIcon(to: CommandLine.arguments[i + 1]) }
if CommandLine.arguments.contains("--self-test") { selfTest() }
#endif
let delegate = AppDelegate()
app.delegate = delegate
app.run()
