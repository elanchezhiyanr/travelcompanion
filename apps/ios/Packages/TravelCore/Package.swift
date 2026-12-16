// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TravelCore",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(name: "TravelCore", targets: ["TravelCore"])
    ],
    targets: [
        .target(name: "TravelCore"),
        .testTarget(name: "TravelCoreTests", dependencies: ["TravelCore"])
    ]
)
