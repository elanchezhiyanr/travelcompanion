// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PlayCore",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(name: "PlayCore", targets: ["PlayCore"])
    ],
    targets: [
        .target(name: "PlayCore"),
        .testTarget(name: "PlayCoreTests", dependencies: ["PlayCore"])
    ]
)
