import AppKit

/// Hides every app that is not allowed while it is active. Never quits anything.
@MainActor
public final class AppBlocker {
    private let isAllowed: (String?) -> Bool
    private let goBack: @MainActor (NSRunningApplication?) -> Void
    private let onAttempt: @MainActor (NSRunningApplication) -> Void
    private lazy var curtain = Curtain(goBack: { [weak self] in self?.leaveBlockedApp() })
    private var policy = BlockPolicy()
    /// Where the user was before switching to a blocked app.
    private var lastAllowedApp: NSRunningApplication?
    /// Switches right after the start come from hiding apps, not from the user.
    private var ignoreAttemptsUntil = Date.distantPast
    private var observers: [NSObjectProtocol] = []
    private var isRecheckPlanned = false
    public private(set) var isActive = false
    public var isCurtainVisible: Bool { curtain.isVisible }

    /// `isAllowed` decides per bundle ID. `goBack` brings the given app to the front, or a safe one for nil.
    /// `onAttempt` reports each time the user switches to a blocked app.
    public init(isAllowed: @escaping (String?) -> Bool, goBack: @escaping @MainActor (NSRunningApplication?) -> Void,
                onAttempt: @escaping @MainActor (NSRunningApplication) -> Void = { _ in }) {
        self.isAllowed = isAllowed
        self.goBack = goBack
        self.onAttempt = onAttempt
    }

    /// Starts blocking and hides everything that is not allowed right away.
    public func start() {
        guard !isActive else { return }
        isActive = true
        policy = BlockPolicy()
        ignoreAttemptsUntil = Date() + 3
        let names = [
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification,
        ]
        observers = names.map { name in
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                MainActor.assumeIsolated {
                    if name == NSWorkspace.didActivateApplicationNotification, let app { self?.countAttempt(app) }
                    self?.enforce()
                }
            }
        }
        enforce()
    }

    /// Stops blocking. Hidden apps stay hidden until the user clicks them.
    public func stop() {
        isActive = false
        observers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        observers = []
        policy = BlockPolicy()
        lastAllowedApp = nil
        curtain.show(false)
    }

    /// Enforces the block. Runs on every app event and additionally on the timer.
    public func enforce() {
        guard isActive else { return }
        for app in NSWorkspace.shared.runningApplications where isBlocked(app) && !app.isHidden {
            app.hide()
        }
        let front = lookAtFront()
        let action = policy.update(front, now: Date())
        curtain.show(policy.isCurtainUp)
        switch action {
        case .none: break
        case .goBackToLastApp: goBack(lastAllowedApp.flatMap { $0.isTerminated ? nil : $0 })
        case .goBackToFallback: goBack(nil)
        }
        if front == .blocked || policy.isCurtainUp { recheckSoon() }
    }

    /// Finds out what is in front and remembers it if the user may return there.
    private func lookAtFront() -> BlockPolicy.Front {
        guard let app = NSWorkspace.shared.frontmostApplication else { return .allowed }
        if app.processIdentifier == ProcessInfo.processInfo.processIdentifier { return .own }
        if isBlocked(app) { return .blocked }
        if app.activationPolicy == .regular { lastAllowedApp = app }
        return .allowed
    }

    /// Looks again shortly, because the timer alone would react too slowly while something is in the way.
    private func recheckSoon() {
        guard !isRecheckPlanned else { return }
        isRecheckPlanned = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.isRecheckPlanned = false
            self?.enforce()
        }
    }

    /// The button on the curtain. The click lets this app take the front from the blocked one
    /// and pass it on. Asking from the background can be ignored by macOS.
    private func leaveBlockedApp() {
        guard isActive else { return }
        NSApp.activate(ignoringOtherApps: true)
        policy.leave(now: Date())
        goBack(nil)
        enforce()
    }

    /// Reports a switch to a blocked app, at most once every 3 seconds.
    private func countAttempt(_ app: NSRunningApplication) {
        guard isActive, isBlocked(app), Date() >= ignoreAttemptsUntil else { return }
        ignoreAttemptsUntil = Date() + 3
        onAttempt(app)
    }

    /// Only regular apps with a Dock icon count, not system services or menu bar apps.
    private func isBlocked(_ app: NSRunningApplication) -> Bool {
        let system = ["com.apple.loginwindow", "com.apple.ScreenSaver.Engine"]
        guard app.activationPolicy == .regular, !app.isTerminated,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              !system.contains(app.bundleIdentifier ?? "") else { return false }
        return !isAllowed(app.bundleIdentifier)
    }
}
