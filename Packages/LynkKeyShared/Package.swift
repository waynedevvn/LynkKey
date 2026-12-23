// swift-tools-version: 6.0
// LynkKeyShared: code shared by the host app and the input method. It depends on LynkKeyEngine so
// both map settings to `EngineOptions` the same way and the host app can drive the real
// engine; unlike LynkKeyEngine, it may use Foundation.

import PackageDescription

let package = Package(
    name: "LynkKeyShared",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LynkKeyShared", targets: ["LynkKeyShared"])
    ],
    dependencies: [
        .package(path: "../LynkKeyEngine")
    ],
    targets: [
        .target(name: "LynkKeyShared", dependencies: ["LynkKeyEngine"]),
        .testTarget(name: "LynkKeySharedTests", dependencies: ["LynkKeyShared", "LynkKeyEngine"]),
    ],
    swiftLanguageModes: [.v6]
)
