import Foundation

public struct AllowedApp: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public init(id: String, name: String) { self.id = id; self.name = name }
}

/// Decides which apps stay usable during a session.
public struct AllowList: Sendable {
    public static let claudeID = "com.anthropic.claudefordesktop"
    public static let finderID = "com.apple.finder"
    /// Always allowed: Claude is where the block sends you, Finder owns the desktop and opens files.
    public static let fixed = [AllowedApp(id: claudeID, name: "Claude"),
                               AllowedApp(id: finderID, name: "Finder")]
    /// Suggested on first launch, if installed.
    public static let suggested = [
        AllowedApp(id: "com.apple.Preview", name: "Preview"),
        AllowedApp(id: "com.openai.codex", name: "ChatGPT"),
        AllowedApp(id: "com.openai.chat", name: "ChatGPT"), // Older versions
        AllowedApp(id: "net.ankiweb.launcher", name: "Anki"),
        AllowedApp(id: "net.ankiweb.dtop", name: "Anki"), // Older versions
    ]
    public private(set) var apps: [AllowedApp]

    public init(apps: [AllowedApp]) { self.apps = apps }

    /// Checks a bundle ID. Apps without one are blocked.
    public func allows(_ id: String?) -> Bool {
        guard let id else { return false }
        return (Self.fixed + apps).contains { $0.id == id }
    }

    /// Adds an app unless it is already allowed.
    public mutating func add(_ app: AllowedApp) {
        if !allows(app.id) { apps.append(app) }
    }

    /// Removes an app from the editable part of the list.
    public mutating func remove(_ id: String) { apps.removeAll { $0.id == id } }
}
