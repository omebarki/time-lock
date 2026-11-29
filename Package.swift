// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TimeLock",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "TimeLockCore"),
        .executableTarget(name: "timelockd", dependencies: ["TimeLockCore"]),
        .executableTarget(name: "timelock-agent", dependencies: ["TimeLockCore"]),
        .executableTarget(name: "timelockctl", dependencies: ["TimeLockCore"]),
        .executableTarget(name: "timelock-menu", dependencies: ["TimeLockCore"]),
        .executableTarget(name: "timelock-setup", dependencies: ["TimeLockCore"]),
        .testTarget(name: "TimeLockCoreTests", dependencies: ["TimeLockCore"]),
    ]
)
