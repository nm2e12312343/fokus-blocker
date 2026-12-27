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
let blocker = AppBlocker(isAllowed: { $0 != dummyID }, goBack: { open(home) },
                         onAttempt: { _ in attempts += 1 })
let timer = Timer(timeInterval: 0.5, repeats: true) { _ in MainActor.assumeIsolated { blocker.enforce() } }
RunLoop.main.add(timer, forMode: .common)

open(dummyURL); wait(2.5)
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
print("Failures:", failures)
exit(failures == 0 ? 0 : 1)
