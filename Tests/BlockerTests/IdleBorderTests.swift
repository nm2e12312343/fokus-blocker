import AppKit
import Testing
@testable import Blocker

@MainActor @Test func borderLetsClicksThrough() {
    _ = NSApplication.shared
    let frames = [NSRect(x: -9000, y: -9000, width: 400, height: 300), NSRect(x: -8000, y: -9000, width: 300, height: 400)]
    let border = IdleBorder(frames: { frames }, pointer: { .zero })
    border.place = .all
    border.show(true)
    border.show(true) // Repeated calls change nothing.
    #expect(border.windows.map(\.frame) == frames)
    for window in border.windows {
        #expect(window.ignoresMouseEvents && !window.isKeyWindow && !window.isOpaque)
        #expect(window.level > .mainMenu)
        #expect(window.collectionBehavior.contains([.canJoinAllSpaces, .fullScreenAuxiliary]))
    }
    border.show(false)
    #expect(!border.isVisible)
}

@Test func borderPicksTheRightScreen() {
    // Main screen, one to the right, one above with negative coordinates.
    let main = NSRect(x: 0, y: 0, width: 1512, height: 982)
    let right = NSRect(x: 1512, y: -100, width: 1920, height: 1080)
    let above = NSRect(x: -400, y: 982, width: 1920, height: 1080)
    let screens = [main, right, above]
    #expect(BorderPlace.pointer.pick(from: screens, pointer: NSPoint(x: 700, y: 400)) == [main])
    #expect(BorderPlace.pointer.pick(from: screens, pointer: NSPoint(x: 2000, y: -50)) == [right])
    #expect(BorderPlace.pointer.pick(from: screens, pointer: NSPoint(x: -300, y: 1500)) == [above])
    #expect(BorderPlace.pointer.pick(from: screens, pointer: NSPoint(x: 9999, y: 9999)) == [main]) // Just unplugged.
    #expect(BorderPlace.main.pick(from: screens, pointer: NSPoint(x: 2000, y: 0)) == [main])
    #expect(BorderPlace.all.pick(from: screens, pointer: .zero) == screens)
    #expect(BorderPlace.pointer.pick(from: [], pointer: .zero).isEmpty)
}

@MainActor @Test func borderFollowsTheChosenPlace() {
    _ = NSApplication.shared
    let frames = [NSRect(x: -9000, y: -9000, width: 400, height: 300), NSRect(x: -8000, y: -9000, width: 300, height: 400)]
    let border = IdleBorder(frames: { frames }, pointer: { NSPoint(x: -7900, y: -8900) })
    for (place, expected) in [(BorderPlace.pointer, [frames[1]]), (.main, [frames[0]]), (.all, frames)] {
        border.place = place
        border.show(true)
        #expect(border.windows.map(\.frame) == expected)
        border.show(false)
    }
}
