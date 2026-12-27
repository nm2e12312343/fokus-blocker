import AppKit
import Testing
@testable import Blocker

/// Really clicks the button, on a curtain far outside the visible screens.
@MainActor @Test func clickOnTheButtonArrives() {
    NSApplication.shared.setActivationPolicy(.prohibited)
    var clicks = 0
    let area = NSRect(x: -9000, y: -9000, width: 1200, height: 800)
    let curtain = Curtain(goBack: { clicks += 1 }, frames: { [area] })
    curtain.show(true)
    #expect(curtain.windows.count == 1)
    let panel = curtain.windows[0]
    #expect(panel.canBecomeKey && panel.contentView!.acceptsFirstMouse(for: nil))
    RunLoop.main.run(until: Date() + 0.2)
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        panel.sendEvent(NSEvent.mouseEvent(with: type, location: NSPoint(x: 600, y: 325), modifierFlags: [],
                                           timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                                           context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
        RunLoop.main.run(until: Date() + 0.1)
    }
    #expect(clicks == 1)
    curtain.show(false)
    #expect(!curtain.isVisible)
}
