// swift-tools-version:6.0
import PackageDescription

// Stands in for DebugSwift's own package once Nix has compiled it.
let package = Package(
    name: "DebugSwift",
    defaultLocalization: "en",
    platforms: [.iOS(.v13)],
    products: [
        .library(name: "DebugSwift", targets: ["DebugSwift", "DebugSwiftResources"])
    ],
    targets: [
        .binaryTarget(name: "DebugSwift", path: "DebugSwift.xcframework"),
        .target(
            name: "DebugSwiftResources",
            path: "DebugSwiftResources",
            resources: [.process("Resources")]
        ),
    ]
)
