// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MacServerTracker",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "ServersCore"),
        .executableTarget(name: "MacServerTracker", dependencies: ["ServersCore"]),
        .testTarget(name: "ServersCoreTests", dependencies: ["ServersCore"]),
    ]
)
