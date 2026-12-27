// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Fokus",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "FocusCore"),
        .target(name: "Blocker"),
        .executableTarget(name: "Fokus", dependencies: ["FocusCore", "Blocker"]),
        .executableTarget(name: "DummyApp"),
        .executableTarget(name: "BlockTest", dependencies: ["FocusCore", "Blocker"]),
        .testTarget(name: "FocusCoreTests", dependencies: ["FocusCore"]),
        .testTarget(name: "BlockerTests", dependencies: ["Blocker"]),
    ]
)
