// swift-tools-version: 6.0
// LynkKeyRefine: what Lynk Key asks an AI service, how, and the list of changes it shows.
// Only the refine helper links it, which alone goes online for AI and holds the keys;
// the input method never does (N2).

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
