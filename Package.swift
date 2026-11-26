// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ZoneTimer",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "ZoneTimer"),
        .testTarget(name: "ZoneTimerTests", dependencies: ["ZoneTimer"]),
    ]
)
