// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ToolsCore",
    platforms: [.macOS(.v26)],
    products: [.library(name: "ToolsCore", targets: ["ToolsCore"])],
    targets: [
        .target(name: "ToolsCore"),
        .testTarget(name: "ToolsCoreTests", dependencies: ["ToolsCore"]),
    ]
)
