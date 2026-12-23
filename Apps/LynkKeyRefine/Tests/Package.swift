// swift-tools-version: 6.0
// The refine helper's unit tests: its sources (symlink "LynkKeyRefineApp/App") minus the entry
// point, so they run with `swift test` and no signing.

import PackageDescription

let package = Package(
    name: "LynkKeyRefineAppTests",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(path: "../../../Packages/LynkKeyRefine"),
        .package(path: "../../../Packages/LynkKeyShared"),
    ],
    targets: [
        .target(
            name: "LynkKeyRefineApp",
            dependencies: ["LynkKeyRefine", "LynkKeyShared"],
            path: "LynkKeyRefineApp",
            exclude: ["App/main.swift"]
        ),
        .testTarget(
            name: "LynkKeyRefineAppTests",
            dependencies: ["LynkKeyRefineApp", "LynkKeyRefine", "LynkKeyShared"],
            path: "LynkKeyRefineAppTests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
