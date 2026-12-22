// swift-tools-version: 6.0
// The host app's unit tests: the app's sources (symlink "Dau/App") minus its entry point,
// with its String Catalog, so they run with `swift test` and no signing. Needs Xcode, not
// only the Command Line Tools (CONTRIBUTING.md, "Chuẩn bị máy").

import PackageDescription

let package = Package(
    name: "DauAppTests",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(path: "../../../Packages/DauRefine"),
        .package(path: "../../../Packages/DauShared"),
    ],
    targets: [
        .target(
            name: "Dau",
            dependencies: ["DauRefine", .product(name: "DauShared", package: "DauShared")],
            path: "Dau",
            // SparkleUpdater.swift imports Sparkle, which this package does not fetch; the
            // update logic it backs is tested through `UpdaterBackend` (Updater.swift).
            exclude: ["App/main.swift", "App/DauApp.swift", "App/SparkleUpdater.swift"],
            resources: [.process("Localizable.xcstrings")]
        ),
        .testTarget(
            name: "DauAppTests",
            dependencies: ["Dau", "DauRefine", .product(name: "DauShared", package: "DauShared")],
            path: "DauAppTests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
