// swift-tools-version: 6.0
// LynkKeyWindowsCore: the shared core as the Windows shell calls it (D1). LynkKeyTyping.dll goes
// into every app that types, so it has the engine only and no Foundation; LynkKeyService.dll is for
// the settings app and has the settings and the AI.

import PackageDescription

let package = Package(
    name: "LynkKeyWindowsCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LynkKeyTyping", type: .dynamic, targets: ["LynkKeyTyping"]),
        .library(name: "LynkKeyService", type: .dynamic, targets: ["LynkKeyService"]),
    ],
    dependencies: [
        .package(path: "../LynkKeyEngine"),
        .package(path: "../LynkKeyShared"),
        .package(path: "../LynkKeyRefine"),
    ],
    targets: [
        .target(name: "LynkKeyWindowsCore", dependencies: ["LynkKeyEngine"]),
        .target(name: "LynkKeyTyping", dependencies: ["LynkKeyWindowsCore", "LynkKeyEngine"]),
        .target(
            name: "LynkKeyService",
            dependencies: ["LynkKeyWindowsCore", "LynkKeyShared", "LynkKeyRefine"]),
        .testTarget(
            name: "LynkKeyWindowsCoreTests",
            dependencies: ["LynkKeyWindowsCore", "LynkKeyService", "LynkKeyShared"]),
    ],
    swiftLanguageModes: [.v6]
)
