// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Mirrim",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "Mirrim"),
        .testTarget(name: "MirrimTests", dependencies: ["Mirrim"]),
    ]
)
