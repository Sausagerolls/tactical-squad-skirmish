// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SkirmishEngine",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "SkirmishEngine", targets: ["SkirmishEngine"]),
        .library(name: "SkirmishLAN", targets: ["SkirmishLAN"]),
    ],
    targets: [
        .target(name: "SkirmishEngine"),
        .target(name: "SkirmishLAN", dependencies: ["SkirmishEngine"]),
        .testTarget(name: "SkirmishEngineTests", dependencies: ["SkirmishEngine"]),
        .testTarget(name: "SkirmishLANTests", dependencies: ["SkirmishLAN"]),
    ]
)
