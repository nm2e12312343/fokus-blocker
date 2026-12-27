import AppKit
import Blocker
import FocusCore

enum Page { case setup, apps, settings, stats }
/// Which of the two linked fields the user typed in. The other one is calculated.
enum BlockField: String { case duration, end }
enum Mode: String, CaseIterable { case short, long, hours }

/// Connects session, allow list and blocker, and stores the settings.
@MainActor
final class FocusModel: ObservableObject {
    @Published private(set) var session: Session?
    @Published private(set) var remaining: TimeInterval = 0
    @Published private(set) var allowList: AllowList { didSet { saveApps() } }
    @Published var mode: Mode { didSet { store.set(mode.rawValue, forKey: "mode") } }
    @Published private(set) var blockField: BlockField { didSet { store.set(blockField.rawValue, forKey: "blockField") } }
    @Published private(set) var blockText: String { didSet { store.set(blockText, forKey: "blockText") } }
    @Published var openBreaks: Bool { didSet { store.set(openBreaks, forKey: "openBreaks") } }

    /// Seconds the button must be held to end a session.
    @Published var holdSeconds: Int { didSet { store.set(holdSeconds, forKey: "holdSeconds") } }
    @Published var sounds: Bool { didSet { store.set(!sounds, forKey: "muted") } }
    @Published var page = Page.setup
    @Published var statsWeek = false
    @Published private(set) var history: History
    static let holdChoices = [5, 15, 30, 60]

    private let store: UserDefaults
    private let watchdog = Watchdog()
    private var lastSave = Date.distantPast
    private var lastTick = Date()
    /// Seconds since the last keyboard or mouse input. Needs no permission.
    private let idleTime: () -> TimeInterval
    private let testRule: ((String?) -> Bool)?
    private var timer: Timer?
    private var activity: NSObjectProtocol?
    private lazy var blocker = AppBlocker(
        isAllowed: { [weak self] id in self?.testRule?(id) ?? self?.allowList.allows(id) ?? true },
        goBack: bringWorkToFront,
        onAttempt: { [weak self] app in self?.recordAttempt(app.localizedName ?? "Unknown app") }
    )
    var isBlocking: Bool { blocker.isActive }

    /// The chosen plan, or nil if the typed time makes no sense.
    var selectedPlan: Plan? {
        switch mode {
        case .short: .short
        case .long: .long
        case .hours: blockLength().map(Plan.block)
        }
    }

    /// Length of the nonstop block if it started now.
    func blockLength(_ now: Date = Date()) -> TimeInterval? {
        switch blockField {
        case .duration: BlockLength.parseDuration(blockText)
        case .end: BlockLength.parseEnd(blockText, now: now, twelveHour: usesTwelveHourClock)
        }
    }

    /// What a field shows: the typed text, or the value that follows from the other field.
    func text(of field: BlockField, now: Date = Date()) -> String {
        if field == blockField { return blockText }
        guard let length = blockLength(now) else { return "" }
        return field == .duration ? BlockLength.format(length) : clock(now + length)
    }

    /// Takes over typed text. Merely clicking into the calculated field changes nothing.
    func type(_ text: String, in field: BlockField) {
        guard text != self.text(of: field) else { return }
        blockField = field
        blockText = text
    }

    /// Makes the block longer or shorter in steps of 30 minutes.
    func step(_ direction: Double) {
        let steps = ((blockLength() ?? 0) / 1800).rounded(direction > 0 ? .down : .up) + direction
        type(BlockLength.format(min(max(steps * 1800, 1800), BlockLength.longest)), in: .duration)
    }

    /// `testRule` replaces the list in the self-test so no real apps get blocked.
    init(store: UserDefaults = .standard, testRule: ((String?) -> Bool)? = nil,
         idleTime: @escaping () -> TimeInterval = secondsSinceInput) {
        self.store = store
        self.idleTime = idleTime
        history = store.data(forKey: "history").flatMap { try? JSONDecoder().decode(History.self, from: $0) } ?? History()
        self.testRule = testRule
        mode = store.string(forKey: "mode").flatMap(Mode.init) ?? .short
        blockField = store.string(forKey: "blockField").flatMap(BlockField.init) ?? .duration
        blockText = store.string(forKey: "blockText") ?? "2 h"
        openBreaks = store.object(forKey: "openBreaks") as? Bool ?? true
        let savedHold = store.integer(forKey: "holdSeconds")
        holdSeconds = Self.holdChoices.contains(savedHold) ? savedHold : 5
        sounds = !store.bool(forKey: "muted")
        let saved = store.data(forKey: "allowedApps").flatMap { try? JSONDecoder().decode([AllowedApp].self, from: $0) }
        allowList = AllowList(apps: saved ?? AllowList.suggested.filter { appURL($0.id) != nil })
    }

    /// Starts a session and blocks immediately.
    func start(_ plan: Plan) { run(Session(plan: plan, start: Date())) }

    /// Continues a session that was cut off by a force quit, crash or restart.
    func resumeIfNeeded() {
        guard let data = store.data(forKey: "session"),
              let saved = try? JSONDecoder().decode(Session.self, from: data) else { return }
        saved.canResume(Date()) ? run(saved) : store.removeObject(forKey: "session")
    }

    private func run(_ new: Session) {
        guard session == nil else { return }
        page = .setup
        lastTick = Date()
        session = new
        remaining = new.remaining(Date())
        saveSession()
        watchdog.start()
        // Keeps macOS from throttling the timer of a background app.
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "Focus session running")
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        updateBlock()
    }

    /// Ends the session and unblocks everything.
    func stop() {
        timer?.invalidate()
        timer = nil
        blocker.stop()
        activity.map(ProcessInfo.processInfo.endActivity)
        activity = nil
        watchdog.stop()
        saveHistory()
        session = nil
        store.removeObject(forKey: "session")
    }

    /// A regular quit or logout: no restart by the watchdog, but the session stays saved.
    func prepareForQuit() {
        if session != nil { saveSession() }
        watchdog.stop()
    }

    func add(_ app: AllowedApp) { if session == nil { allowList.add(app) } }
    func remove(_ id: String) { if session == nil { allowList.remove(id) } }

    /// Advances the time, plays a sound on changes and enforces the block.
    private func tick() {
        guard var s = session else { return }
        let now = Date()
        if s.phase == .focus && !s.isPaused { history.addTime(now.timeIntervalSince(lastTick), idle: idleTime(), at: now) }
        lastTick = now
        let event = s.tick(now)
        if event == .finished || (event == .phaseChanged && s.phase == .rest) { history.addRound(at: now) }
        if event == .finished {
            play("Glass")
            return stop()
        }
        session = s
        remaining = s.remaining(now)
        if event == .pauseEnded { play("Ping") }
        if event == .phaseChanged { play(s.phase == .rest ? "Glass" : "Ping") }
        if event != nil || now.timeIntervalSince(lastSave) > 5 { saveSession() }
        updateBlock()
    }

    /// Blocks during focus. Breaks and pauses are open, unless the user turned that off.
    private func updateBlock() {
        guard let session else { return }
        if openBreaks && (session.phase == .rest || session.isPaused) {
            blocker.stop()
        } else if blocker.isActive {
            blocker.enforce()
        } else {
            blocker.start()
        }
    }

    /// Stops the time, or lets it run again.
    func togglePause() {
        guard var s = session, s.phase == .focus else { return }
        tick()
        s = session ?? s
        s.isPaused ? s.resume(Date()) : s.pause(Date())
        guard session != nil else { return }
        session = s
        saveSession()
        updateBlock()
    }

    private func play(_ sound: String) { if sounds { NSSound(named: sound)?.play() } }

    private func saveSession() {
        lastSave = Date()
        saveHistory()
        store.set(try? JSONEncoder().encode(session), forKey: "session")
    }

    private func saveHistory() { store.set(try? JSONEncoder().encode(history), forKey: "history") }

    /// Counts switching to a blocked app. Breaks do not count.
    func recordAttempt(_ name: String) {
        if let session, session.phase == .focus, !session.isPaused { history.addAttempt(name, at: Date()) }
    }

    private func saveApps() {
        store.set(try? JSONEncoder().encode(allowList.apps), forKey: "allowedApps")
    }
}

/// Whether the user's region writes times with am and pm.
let usesTwelveHourClock = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current)?.contains("a") ?? false

/// Seconds since the last keyboard or mouse input anywhere on the Mac.
func secondsSinceInput() -> TimeInterval {
    CGEventType(rawValue: ~0).map {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0)
    } ?? 0
}

/// Where an app is installed, or nil.
func appURL(_ id: String) -> URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) }

/// Brings the given app to the front. Without one, or if it is gone, Claude, or Finder if Claude is not installed.
@MainActor
func bringWorkToFront(_ app: NSRunningApplication?) {
    guard let url = app?.bundleURL ?? appURL(AllowList.claudeID) ?? appURL(AllowList.finderID) else { return }
    if NSApp.isActive, let id = Bundle(url: url)?.bundleIdentifier { NSApp.yieldActivation(toApplicationWithBundleIdentifier: id) }
    let config = NSWorkspace.OpenConfiguration()
    config.activates = true
    NSWorkspace.shared.openApplication(at: url, configuration: config)
}
