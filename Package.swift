// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "VisualMind",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "VisualMind", path: "Sources/VisualMind")
    ]
)
