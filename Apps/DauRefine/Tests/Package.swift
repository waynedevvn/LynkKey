// swift-tools-version: 6.0
// The refine helper's unit tests: its sources (symlink "DauRefineApp/App") minus the entry
// point, so they run with `swift test` and no signing.

import PackageDescription

let package = Package(
    name: "DauRefineAppTests",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(path: "../../../Packages/DauRefine"),
        .package(path: "../../../Packages/DauShared"),
    ],
    targets: [
        .target(
            name: "DauRefineApp",
            dependencies: ["DauRefine", "DauShared"],
            path: "DauRefineApp",
            exclude: ["App/main.swift", "App/RefineCapture.swift"]
        ),
        .testTarget(
            name: "DauRefineAppTests",
            dependencies: ["DauRefineApp", "DauRefine", "DauShared"],
            path: "DauRefineAppTests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
