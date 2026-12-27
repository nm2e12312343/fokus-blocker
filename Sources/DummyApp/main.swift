import AppKit

// Harmless app for BlockTest. --fullscreen goes full screen, --stubborn keeps pushing itself forward.
// Quits by itself after 40 seconds.
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 320, height: 160),
                      styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
window.title = "Dummy (test)"
window.collectionBehavior = [.fullScreenPrimary]
window.makeKeyAndOrderFront(nil)
if CommandLine.arguments.contains("--fullscreen") {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { window.toggleFullScreen(nil) }
}
if CommandLine.arguments.contains("--stubborn") {
    let t = Timer(timeInterval: 0.05, repeats: true) { _ in
        MainActor.assumeIsolated { app.unhide(nil); app.activate(ignoringOtherApps: true) }
    }
    RunLoop.main.add(t, forMode: .common)
}
DispatchQueue.main.asyncAfter(deadline: .now() + 40) { app.terminate(nil) }
app.activate()
app.run()
