// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MenuBoardCore",
    platforms: [.macOS(.v26)],
    products: [.library(name: "MenuBoardCore", targets: ["MenuBoardCore"])],
    targets: [
        .target(name: "MenuBoardCore"),
        .testTarget(name: "MenuBoardCoreTests", dependencies: ["MenuBoardCore"]),
    ]
)
