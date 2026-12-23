// swift-tools-version: 6.0
// LynkKeyRefine: what Lynk Key asks an AI tool, how it runs them, and the list of changes it shows.
// The refine helper runs the tools and the host app lists them; the input method never links it:
// it starts no tool and never goes online (N2).

import PackageDescription

let package = Package(
    name: "LynkKeyRefine",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LynkKeyRefine", targets: ["LynkKeyRefine"])
    ],
    dependencies: [.package(path: "../LynkKeyShared")],
    targets: [
        .target(name: "LynkKeyRefine", dependencies: ["LynkKeyShared"]),
        .testTarget(name: "LynkKeyRefineTests", dependencies: ["LynkKeyRefine", "LynkKeyShared"]),
    ],
    swiftLanguageModes: [.v6]
)
