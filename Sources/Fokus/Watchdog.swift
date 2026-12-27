import Foundation

/// Reopens Fokus if it is force quit during a session. The saved session then continues.
@MainActor
final class Watchdog {
    private var process: Process?

    /// Starts a tiny shell loop that waits for this process to disappear.
    func start() {
        let bundle = Bundle.main.bundlePath
        guard process == nil, bundle.hasSuffix(".app") else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", #"while kill -0 "$1" 2>/dev/null; do sleep 1; done; open "$2""#,
                       "fokus-watchdog", String(ProcessInfo.processInfo.processIdentifier), bundle]
        try? p.run()
        process = p
    }

    func stop() {
        process?.terminate()
        process = nil
    }
}
