// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "GitSwitcher",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "GitSwitcher",
            path: "Sources/GitSwitcher"
        ),
        .testTarget(
            name: "GitSwitcherTests",
            dependencies: ["GitSwitcher"]
        ),
    ]
)
