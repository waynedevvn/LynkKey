// swift-tools-version: 6.0
// The host app's unit tests: the app's sources (symlink "LynkKey/App") minus its entry point,
// with its String Catalog, so they run with `swift test` and no signing. Needs Xcode, not
// only the Command Line Tools (CONTRIBUTING.md, "Chuẩn bị máy").

import PackageDescription

let package = Package(
    name: "LynkKeyAppTests",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(path: "../../../Packages/LynkKeyRefine"),
        .package(path: "../../../Packages/LynkKeyShared"),
    ],
    targets: [
        .target(
            name: "LynkKey",
            dependencies: [
                "LynkKeyRefine", .product(name: "LynkKeyShared", package: "LynkKeyShared"),
            ],
            path: "LynkKey",
            // SparkleUpdater.swift imports Sparkle, which this package does not fetch; the
            // update logic it backs is tested through `UpdaterBackend` (Updater.swift).
            exclude: ["App/main.swift", "App/LynkKeyApp.swift", "App/SparkleUpdater.swift"],
            resources: [.process("Localizable.xcstrings")]
        ),
        .testTarget(
            name: "LynkKeyAppTests",
            dependencies: [
                "LynkKey", "LynkKeyRefine",
                .product(name: "LynkKeyShared", package: "LynkKeyShared"),
            ],
            path: "LynkKeyAppTests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
