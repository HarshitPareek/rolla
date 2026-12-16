// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Rolla",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "Rolla", path: "Sources/Rolla")
    ]
)
