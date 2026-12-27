import AppKit

/// Hides every app that is not allowed while it is active. Never quits anything.
@MainActor
public final class AppBlocker {
    private let isAllowed: (String?) -> Bool
    private let goBack: @MainActor () -> Void
    private let onAttempt: @MainActor (NSRunningApplication) -> Void
    private let curtain: Curtain
    /// Switches right after the start come from hiding apps, not from the user.
    private var ignoreAttemptsUntil = Date.distantPast
    private var observers: [NSObjectProtocol] = []
    /// Moments when a blocked app was in front despite the block.
    private var intrusions: [Date] = []
    private var lastGoBack = Date.distantPast
    public private(set) var isActive = false
    public var isCurtainVisible: Bool { curtain.isVisible }

    /// `isAllowed` decides per bundle ID, `goBack` brings an allowed app to the front,
    /// `onAttempt` reports each time the user switches to a blocked app.
    public init(isAllowed: @escaping (String?) -> Bool, goBack: @escaping @MainActor () -> Void,
                onAttempt: @escaping @MainActor (NSRunningApplication) -> Void = { _ in }) {
        self.isAllowed = isAllowed
        self.goBack = goBack
        self.onAttempt = onAttempt
        curtain = Curtain(goBack: goBack)
    }

    /// Starts blocking and hides everything that is not allowed right away.
    public func start() {
        guard !isActive else { return }
        isActive = true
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
        intrusions = []
        curtain.show(false)
    }

    /// Enforces the block. Runs on every app event and additionally on the timer.
    public func enforce() {
        guard isActive else { return }
        for app in NSWorkspace.shared.runningApplications where isBlocked(app) && !app.isHidden {
            app.hide()
        }
        let now = Date()
        intrusions.removeAll { now.timeIntervalSince($0) > 3 }
        if let front = NSWorkspace.shared.frontmostApplication, isBlocked(front) {
            intrusions.append(now)
            if now.timeIntervalSince(lastGoBack) > 0.4 {
                lastGoBack = now
                goBack()
            }
        }
        // An app that keeps pushing forward or cannot be hidden gets covered instead.
        if intrusions.count >= 4 { curtain.show(true) }
        if intrusions.isEmpty { curtain.show(false) }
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
