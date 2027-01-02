import AppKit
import Blocker
import FocusCore

// Tests the blocker against DummyApp. Only the dummy is blocked, real apps are left alone.
let dummyID = "local.fokus.dummy"
let dummyURL = URL(fileURLWithPath: CommandLine.arguments[1])
var failures = 0
var attempts = 0

@MainActor func wait(_ s: TimeInterval) { RunLoop.main.run(until: Date() + s) }
@MainActor func front() -> String { NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "-" }
@MainActor func dummy() -> NSRunningApplication? {
    NSRunningApplication.runningApplications(withBundleIdentifier: dummyID).first
}
@MainActor func check(_ name: String, _ ok: Bool) {
    print(ok ? "ok    " : "FAILED", name, "| front:", front(), "| hidden:", dummy()?.isHidden ?? false)
    if !ok { failures += 1 }
}
@MainActor func open(_ url: URL, _ args: [String] = []) {
    let config = NSWorkspace.OpenConfiguration()
    config.activates = true
    config.arguments = args
    NSWorkspace.shared.openApplication(at: url, configuration: config)
}
@MainActor func quitDummy() { dummy()?.terminate(); wait(1.5) }

NSApplication.shared.setActivationPolicy(.accessory)
let home = NSWorkspace.shared.urlForApplication(withBundleIdentifier: AllowList.claudeID)
    ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: AllowList.finderID)!
let blocker = AppBlocker(isAllowed: { $0 != dummyID }, goBack: { open($0?.bundleURL ?? home) },
                         onAttempt: { _ in attempts += 1 })
let timer = Timer(timeInterval: 0.5, repeats: true) { _ in MainActor.assumeIsolated { blocker.enforce() } }
RunLoop.main.add(timer, forMode: .common)

/// Clicks "Back to work" on the first curtain window.
@MainActor func clickCurtainButton() {
    guard let panel = NSApp.windows.first(where: { $0.isVisible && $0.frame == NSScreen.screens.first?.frame }) else { return }
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let e = NSEvent.mouseEvent(with: type, location: NSPoint(x: panel.frame.width / 2, y: panel.frame.height / 2 - 75),
                                   modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                   windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        panel.sendEvent(e)
        wait(0.05)
    }
}
/// The app keeps pushing forward during the click, so only the button can remove the curtain.
@MainActor func testButton() {
    open(dummyURL, ["--stubborn"]); wait(1.5)
    blocker.start(); wait(2.5)
    var staysUp = blocker.isCurtainVisible
    for _ in 0..<20 { wait(0.05); staysUp = staysUp && blocker.isCurtainVisible }
    check("curtain stays up without a click", staysUp)
    clickCurtainButton()
    var delay = 0.0
    while blocker.isCurtainVisible && delay < 1 { wait(0.02); delay += 0.02 }
    check("Back to work removes the curtain at once (\(Int(delay * 1000)) ms)", delay < 0.5)
    blocker.stop(); quitDummy()
}
/// Shows the idle border on the real screens for a few seconds.
@MainActor func testBorder() {
    let before = front(), border = IdleBorder(), screens = NSScreen.screens
    let top = screens[0].frame.maxY
    /// Frames of our own windows, as the window server reports them.
    func shown() -> [NSRect] {
        let list = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        return list.filter { $0[kCGWindowOwnerPID as String] as? Int32 == getpid() }.compactMap {
            guard let b = $0[kCGWindowBounds as String] as? [String: CGFloat] else { return nil }
            return NSRect(x: b["X"]!, y: top - b["Y"]! - b["Height"]!, width: b["Width"]!, height: b["Height"]!)
        }
    }
    border.show(true); wait(5)
    if CommandLine.arguments.contains("--border-only") {
        print("screens:", screens.map(\.frame)); print("windows:", shown()); print("wanted: ", NSApp.windows.filter(\.isVisible).map { ($0.frame, $0.screen?.frame ?? .zero, $0.isOnActiveSpace, $0.occlusionState.contains(.visible)) })
    }
    check("border on all screens in the right place", Set(shown().map(NSStringFromRect)) == Set(screens.map { NSStringFromRect($0.frame) }))
    border.show(false); wait(0.3)
    border.place = .pointer
    border.show(true); wait(1)
    let pointer = NSEvent.mouseLocation
    check("border only on the screen with the pointer", shown().count == 1 && NSMouseInRect(pointer, shown()[0], false))
    border.show(false); wait(0.3)
    border.place = .main
    border.show(true); wait(1)
    check("border only on the main screen", shown() == [screens[0].frame])
    check("border leaves the active app alone", front() == before && !NSApp.isActive)
    border.show(false); wait(0.3)
    check("border is gone", shown().isEmpty)
}
if CommandLine.arguments.contains("--border-only") {
    testBorder()
    exit(failures == 0 ? 0 : 1)
}
if CommandLine.arguments.contains("--button-only") {
    testButton()
    exit(failures == 0 ? 0 : 1)
}
open(dummyURL); wait(2.5)
if dummy()?.isHidden == true {
    print("Something else hides the dummy. End the running Fokus session first.")
    quitDummy()
    exit(2)
}
check("visible without a block", dummy()?.isHidden == false)
blocker.start(); wait(3.5)
check("starting does not count as an attempt", attempts == 0)
check("running app gets hidden", dummy()?.isHidden == true && front() != dummyID)
open(dummyURL); wait(2.5)
check("opened again, hidden again", dummy()?.isHidden == true && front() != dummyID)
check("counted as one attempt", attempts == 1)
dummy()?.unhide(); wait(1.5)
check("unhidden, hidden again", dummy()?.isHidden == true)
quitDummy()
open(dummyURL); wait(2.5)
check("fresh launch gets hidden", dummy()?.isHidden == true && front() != dummyID)
blocker.stop(); open(dummyURL); wait(2)
check("usable after the block ends", dummy()?.isHidden == false)
quitDummy()
open(dummyURL, ["--fullscreen"]); wait(4)
blocker.start(); wait(4)
check("full screen app is blocked", front() != dummyID || blocker.isCurtainVisible)
blocker.stop(); quitDummy()
open(dummyURL, ["--stubborn"]); wait(2)
blocker.start()
var sawCurtain = false
for _ in 0..<20 { wait(0.25); sawCurtain = sawCurtain || blocker.isCurtainVisible }
check("stubborn app gets the curtain", sawCurtain)
blocker.stop()
check("curtain is gone after the block", !blocker.isCurtainVisible)
quitDummy()

testButton()
testBorder()
print("Failures:", failures)
exit(failures == 0 ? 0 : 1)
