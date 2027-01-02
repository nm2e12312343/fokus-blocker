#if DEBUG
import AppKit
import Blocker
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

/// Draws every window state in light and dark as PNG files without blocking anything.
@MainActor
func renderImages(to folder: String) -> Never {
    func model(_ change: (FocusModel) -> Void) -> AnyView {
        let model = FocusModel(store: freshStore())
        change(model)
        return AnyView(FocusView(model: model))
    }
    func running(_ plan: Plan, after seconds: TimeInterval, paused: Bool = false) -> AnyView {
        let start = Calendar.current.date(bySettingHour: 10, minute: 10, second: 0, of: Date())!
        var session = Session(plan: plan, start: start)
        var now = start
        while now < start + seconds { now += 10; _ = session.tick(now) }
        if paused { session.pause(now) }
        return AnyView(RunningView(session: session, now: now, openBreaks: true, holdSeconds: 5,
                                   showApps: {}, togglePause: {}, restart: {}, repeatBreak: {}, stop: {}).padding(16).frame(width: FocusView.width).tint(.blue))
    }
    let views: [(String, AnyView)] = [
        ("setup", model { $0.mode = .hours }),
        ("pomodoro", model { _ in }),
        ("deepwork", model { $0.mode = .long }),
        ("invalid", model { $0.mode = .hours; $0.type("nonsense", in: .duration) }),
        ("running", running(.short, after: 400)),
        ("running-block", running(.hours(4), after: 1300)),
        ("running-second", running(.long, after: 4200)),
        ("paused", running(.short, after: 400, paused: true)),
        ("break", running(.short, after: 1600)),
        ("reminder", AnyView(ReminderPicture(timer: running(.long, after: 400)))),
        ("apps", model { $0.page = .apps }),
        ("apps-locked", AnyView(FocusView(model: {
            let m = FocusModel(store: freshStore(), testRule: { _ in true }) // Blocks nothing.
            m.start(.short)
            m.page = .apps
            return m
        }()))),
        ("settings", model { $0.page = .settings }),
        ("empty-statistics", model { $0.page = .stats }),
        ("statistics", AnyView(FocusView(model: {
            let m = FocusModel(store: exampleStore())
            m.page = .stats
            m.statsWeek = true
            return m
        }()))),
    ]
    for (name, view) in views {
        for (suffix, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: [.borderless],
                                  backing: .buffered, defer: false)
            NSApp.appearance = NSAppearance(named: appearance)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            window.setFrameOrigin(NSPoint(x: -6000, y: -6000))
            window.orderFrontRegardless()
            RunLoop.main.run(until: Date() + 0.4)
            writePNG(capture(window), to: "\(folder)/\(name)-\(suffix).png")
            window.orderOut(nil)
        }
    }
    exit(0)
}

/// A plain desktop with the red border, for the README.
private struct ReminderPicture: View {
    private struct Border: NSViewRepresentable {
        func makeNSView(context: Context) -> IdleBorderView { IdleBorderView(frame: NSRect(x: 0, y: 0, width: 830, height: 440)) }
        func updateNSView(_ view: IdleBorderView, context: Context) {}
    }
    let timer: AnyView
    var body: some View {
        timer.background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .frame(width: 830, height: 440)
            .background(LinearGradient(colors: [Color(white: 0.5), Color(white: 0.34)], startPoint: .top, endPoint: .bottom))
            .overlay { Border() }
    }
}

/// Takes a picture of one of our own windows, the way the screen would show it. Needs no permission.
@MainActor
private func capture(_ window: NSWindow) -> CGImage? {
    typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
    guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return nil }
    let onlyThisWindow: UInt32 = 1 << 3, withoutFrameInFullResolution: UInt32 = 1 << 0 | 1 << 3
    return unsafeBitCast(symbol, to: Capture.self)(.null, onlyThisWindow, UInt32(window.windowNumber), withoutFrameInFullResolution)?
        .takeRetainedValue()
}

/// Draws the app icon in all sizes that iconutil expects.
@MainActor
func renderIcon(to folder: String) -> Never {
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let renderer = ImageRenderer(content: AppIcon(size: CGFloat(points * scale)))
            writePNG(renderer.cgImage, to: "\(folder)/icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png")
        }
    }
    exit(0)
}

/// Writes only the pixels in sRGB, without the color profile or any details of this Mac's display.
private func writePNG(_ image: CGImage?, to path: String) {
    guard let image, let space = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    guard let result = context.makeImage() else { return }
    try? NSBitmapImageRep(cgImage: result).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
}

/// Drives the window with mouse events, off screen, and checks the flow. Blocks no real app.
@MainActor
func selfTest() -> Never {
    let store = freshStore()
    var idle = 0.0
    let border = IdleBorder(frames: { [NSRect(x: -9000, y: -9000, width: 400, height: 300),
                                       NSRect(x: -8000, y: -9000, width: 300, height: 400)] })
    let model = FocusModel(store: store, testRule: { $0 != "local.fokus.dummy" }, idleTime: { idle }, border: border)
    model.sounds = false // Tests run many short phases, so they stay silent.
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

    let startButton: CGFloat = 234, right: CGFloat = 250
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

    check("breaks are open by default", model.openBreaks)
    press(x: right, top: startButton)
    check("start button starts 25/5 and blocks", model.session?.plan == .short && model.isBlocking)
    model.remove("com.apple.Preview")
    check("list is locked during a session", model.allowList.allows("com.apple.Preview"))
    let holdButton = startButton
    let left: CGFloat = 50
    press(x: right, top: startButton)
    let frozen = model.remaining
    wait(1.2)
    check("pause button stops the time and opens the apps", model.session?.isPaused == true && !model.isBlocking
        && abs(model.remaining - frozen) < 0.01)
    model.openBreaks = false
    wait(0.7)
    check("pause without open apps keeps blocking", model.session?.isPaused == true && model.isBlocking)
    model.openBreaks = true
    let countedBefore = model.history.total(1, until: Date()).focus
    wait(1.2)
    check("a pause does not count as focus time", abs(model.history.total(1, until: Date()).focus - countedBefore) < 0.01)
    press(x: right, top: startButton)
    wait(0.8)
    check("resume continues where it stopped", model.session?.isPaused == false && model.isBlocking
        && model.remaining < frozen && frozen - model.remaining < 3)
    let focusBefore = model.history.total(1, until: Date())
    let round = Date()
    press(x: 166, top: startButton)
    check("reset button starts the round again", model.session?.phase == .focus && model.isBlocking
        && (model.session?.end ?? round) >= round + 1500)
    let focusAfter = model.history.total(1, until: Date())
    check("reset keeps the focus time and adds no round", focusAfter.focus > focusBefore.focus && focusAfter.rounds == focusBefore.rounds)
    press(x: left, top: holdButton, duration: 2)
    check("holding 2 seconds does not end it", model.session != nil && model.isBlocking)
    press(x: left, top: holdButton, duration: 5.5)
    check("holding 5 seconds ends it", model.session == nil && !model.isBlocking)

    model.type("1.5", in: .duration)
    press(x: 240, top: 32)
    check("third choice selects nonstop mode", model.mode == .hours)
    fit()
    /// Types into the nth text field the way a user would.
    func enter(_ text: String, field: Int) {
        func all(_ v: NSView) -> [NSTextField] { v.subviews.flatMap { ($0 as? NSTextField).map { $0.isEditable ? [$0] : [] } ?? all($0) } }
        let fields = all(host).sorted { $0.convert($0.bounds, to: nil).maxY > $1.convert($1.bounds, to: nil).maxY }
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
    check("stepping still works", model.blockLength() == 7200)
    press(x: 270, top: 105)
    check("plus button adds 30 minutes", model.blockLength() == 9000)
    press(x: 30, top: 105)
    check("minus button takes 30 minutes", model.blockLength() == 7200)

    model.type("1.5", in: .duration)
    fit()
    press(x: right, top: startButton)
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

    model.start(.pomodoro(focus: 2, rest: 30))
    wait(2.6)
    let firstBreak = model.session?.end
    fit()
    press(x: 166, top: startButton)
    check("reset button starts the break again", model.session?.phase == .rest && !model.isBlocking
        && (model.session?.end ?? .distantPast) > (firstBreak ?? .distantFuture))
    model.stop()
    model.start(.pomodoro(focus: 3, rest: 1))
    wait(4.8)
    fit()
    check("second round runs", model.session?.phase == .focus && model.session?.completedFocusPhases == 1)
    press(x: 182, top: startButton, duration: 0.05)
    check("missed break can be taken again", model.session?.phase == .rest && model.session?.completedFocusPhases == 1 && !model.isBlocking)
    model.stop()

    model.idleWarning = 1
    idle = 600
    model.start(.pomodoro(focus: 5, rest: 5))
    wait(0.6)
    check("no border right after the start", !border.isVisible)
    wait(1.2)
    check("border without input", border.isVisible && model.isBlocking)
    idle = 0
    wait(0.7)
    check("border disappears with the first input", !border.isVisible)
    idle = 600
    wait(0.7)
    check("border comes back", border.isVisible)
    model.togglePause()
    wait(1.6)
    check("no border during a pause", !border.isVisible)
    model.togglePause()
    wait(1.7)
    check("border after the pause", border.isVisible)
    wait(2.2)
    check("no border during a break", model.session?.phase == .rest && !border.isVisible)
    model.stop()
    model.idleWarning = 0
    model.start(.short)
    wait(1.7)
    check("border can be turned off", !border.isVisible)
    model.idleWarning = 1
    wait(0.7)
    model.stop()
    check("no border after the session", !border.isVisible)
    model.idleWarning = 600
    idle = 0
    check("all screens is the default", model.borderPlace == .all && border.place == .all)
    model.borderPlace = .main
    check("chosen screen reaches the border", border.place == .main)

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
        && reloaded.holdSeconds == 15 && !reloaded.sounds && reloaded.idleWarning == 600
        && reloaded.borderPlace == .main && reloaded.border.place == .main)
    UserDefaults().removePersistentDomain(forName: "local.fokus.development")
    print("Failures:", failures)
    exit(failures == 0 ? 0 : 1)
}
#endif
