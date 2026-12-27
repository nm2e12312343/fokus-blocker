#if DEBUG
import AppKit
import FocusCore
import SwiftUI

/// Temporary settings, so development runs never touch the real ones.
@MainActor
private func freshStore() -> UserDefaults {
    let name = "local.fokus.development"
    UserDefaults().removePersistentDomain(forName: name)
    return UserDefaults(suiteName: name)!
}

/// Made-up numbers for the screenshot.
@MainActor
private func exampleStore() -> UserDefaults {
    var history = History()
    for (daysAgo, minutes) in [(6, 95), (5, 150), (4, 0), (3, 210), (2, 120), (1, 175), (0, 80)] {
        let day = Date() - Double(daysAgo) * 86400
        for i in 0..<(minutes * 2) { history.addTime(30, idle: i % 12 == 0 ? 600 : 0, at: day) }
        for _ in 0..<(minutes / 25) { history.addRound(at: day) }
        for i in 0..<(minutes / 40) { history.addAttempt(i % 3 == 0 ? "Mail" : "Safari", at: day) }
    }
    let store = freshStore()
    store.set(try? JSONEncoder().encode(history), forKey: "history")
    return store
}

/// Draws the window states as PNG files without blocking anything.
@MainActor
func renderImages(to folder: String) -> Never {
    let hours = FocusModel(store: freshStore())
    hours.mode = .hours
    let settings = FocusModel(store: freshStore())
    settings.page = .settings
    let stats = FocusModel(store: exampleStore())
    stats.page = .stats
    stats.statsWeek = true
    let running = Session(plan: .hours(2), start: Date() - 1200)
    let views: [(String, AnyView)] = [
        ("setup", AnyView(FocusView(model: hours))),
        ("running", AnyView(RunningView(session: running, remaining: running.remaining(Date()), openBreaks: false,
                                        holdSeconds: 5, stop: {}).padding(16).frame(width: 320))),
        ("settings", AnyView(FocusView(model: settings))),
        ("statistics", AnyView(FocusView(model: stats))),
    ]
    for (name, view) in views {
        let host = NSHostingView(rootView: view.background(Color.panel))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: [.borderless],
                              backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { continue }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(folder)/\(name).png"))
    }
    exit(0)
}

/// Drives the window with mouse events, off screen, and checks the flow. Blocks no real app.
@MainActor
func selfTest() -> Never {
    let store = freshStore()
    var idle = 0.0
    let model = FocusModel(store: store, testRule: { $0 != "local.fokus.dummy" }, idleTime: { idle })
    var failures = 0

    func wait(_ s: TimeInterval) {
        let end = Date() + s
        while Date() < end {
            if let e = NSApp.nextEvent(matching: .any, until: min(end, Date() + 0.05), inMode: .default, dequeue: true) {
                NSApp.sendEvent(e)
            }
        }
    }
    func check(_ what: String, _ ok: Bool) { print(ok ? "ok    " : "FAILED", what); if !ok { failures += 1 } }

    NSApp.finishLaunching()
    let host = NSHostingView(rootView: FocusView(model: model))
    let window = NSPanel(contentRect: NSRect(x: -5000, y: -5000, width: 320, height: 420),
                         styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    window.contentView = host
    func fit() { wait(0.2); window.setContentSize(host.fittingSize); wait(0.2) }
    window.orderFrontRegardless()
    fit()

    /// Presses the point `x`, `top` points below the upper edge, for `duration` seconds.
    func press(x: CGFloat = 160, top: CGFloat, duration: TimeInterval = 0.1) {
        let point = NSPoint(x: x, y: host.frame.height - top)
        for (type, pause) in [(NSEvent.EventType.leftMouseDown, duration), (.leftMouseUp, 0.4)] {
            let e = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                                       timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                       context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)!
            NSApp.postEvent(e, atStart: false)
            wait(pause)
        }
        fit()
    }

    press(top: 150)
    check("start button starts 25/5 and blocks", model.session?.plan == .short && model.isBlocking)
    model.remove("com.apple.Preview")
    check("list is locked during a session", model.allowList.allows("com.apple.Preview"))
    let holdButton = host.frame.height - 35
    press(top: holdButton, duration: 2)
    check("holding 2 seconds does not end it", model.session != nil && model.isBlocking)
    press(top: holdButton, duration: 5.5)
    check("holding 5 seconds ends it", model.session == nil && !model.isBlocking)

    model.type("1.5", in: .duration)
    press(x: 255, top: 86)
    check("third tile selects hours mode", model.mode == .hours)
    fit()
    /// Types into the nth text field the way a user would.
    func enter(_ text: String, field: Int) {
        func all(_ v: NSView) -> [NSTextField] { v.subviews.flatMap { ($0 as? NSTextField).map { $0.isEditable ? [$0] : [] } ?? all($0) } }
        let fields = all(host).sorted { $0.convert($0.bounds, to: nil).minX < $1.convert($1.bounds, to: nil).minX }
        guard fields.count == 2 else { return check("two time fields", false) }
        window.makeFirstResponder(fields[field])
        fields[field].currentEditor()?.selectAll(nil)
        (fields[field].currentEditor() as? NSTextView)?.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
        wait(0.3)
    }
    let target = Calendar.current.dateInterval(of: .minute, for: Date() + 3 * 3600)!.start
    enter(target.formatted(.verbatim("\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)",
                                     timeZone: .current, calendar: .current)), field: 1)
    check("typed end time sets the length", model.blockField == .end
        && abs((model.blockLength() ?? 0) - target.timeIntervalSinceNow) < 1)
    enter("nonsense", field: 1)
    check("nonsense cannot be started", model.selectedPlan == nil)
    enter("1.5", field: 0)
    check("typed duration sets the length", model.blockField == .duration && model.blockLength() == 5400)
    model.step(1)
    check("arrows still work", model.blockLength() == 7200)
    model.type("1.5", in: .duration)
    fit()
    press(top: 226)
    check("hours mode starts for 1.5 h and blocks", model.session?.plan == .block(5400) && model.isBlocking)
    model.stop()
    model.start(.block(2))
    wait(1)
    check("fixed block is blocking", model.isBlocking)
    wait(2)
    check("fixed block ends by itself", model.session == nil && !model.isBlocking)

    for open in [false, true] {
        model.openBreaks = open
        model.start(.pomodoro(focus: 2, rest: 2))
        wait(3)
        check("break, allow everything \(open ? "on" : "off")", model.session?.phase == .rest && model.isBlocking == !open)
        wait(2)
        check("then focus and blocking again", model.session?.phase == .focus && model.isBlocking)
        model.stop()
    }

    model.start(.hours(1))
    let end = model.session?.end
    let revived = FocusModel(store: store, testRule: { $0 != "local.fokus.dummy" })
    revived.resumeIfNeeded()
    check("saved session continues after a crash", end != nil && revived.session?.end == end && revived.isBlocking)
    revived.stop()
    model.stop()
    let clean = FocusModel(store: store)
    clean.resumeIfNeeded()
    check("ended session does not come back", clean.session == nil)

    let before = model.history.total(1, until: Date())
    model.start(.pomodoro(focus: 3, rest: 3))
    model.recordAttempt("Dummy")
    wait(1.6)
    idle = 600
    wait(2.4)
    model.recordAttempt("Dummy")
    wait(1)
    model.stop()
    let after = model.history.total(1, until: Date())
    let focus = after.focus - before.focus, active = after.active - before.active
    check("only the focus phase is counted (\(focus) s)", abs(focus - 3) < 0.7)
    check("time without input is not active (\(active) s)", active > 0.9 && active < 2.1)
    check("one round, attempt in the break ignored", after.rounds == before.rounds + 1 && after.attempts["Dummy"] == 1)
    check("statistics are saved", FocusModel(store: store).history == model.history)
    idle = 0

    model.holdSeconds = 15
    model.sounds = false
    model.remove("com.apple.Preview")
    let reloaded = FocusModel(store: store)
    check("settings are saved", !reloaded.allowList.allows("com.apple.Preview") && reloaded.openBreaks
        && reloaded.mode == .hours && reloaded.blockLength() == 5400
        && reloaded.holdSeconds == 15 && !reloaded.sounds)
    UserDefaults().removePersistentDomain(forName: "local.fokus.development")
    print("Failures:", failures)
    exit(failures == 0 ? 0 : 1)
}
#endif
