// swift-tools-version: 6.0
// DauRefine: what Dấu asks an AI tool, how it runs them, and the list of changes it shows.
// Only the refine helper links it: the input method never starts a process or goes online (N2).

import PackageDescription

let package = Package(
    name: "DauRefine",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "DauRefine", targets: ["DauRefine"])
    ],
    targets: [
        .target(name: "DauRefine"),
        .testTarget(name: "DauRefineTests", dependencies: ["DauRefine"]),
    ],
    swiftLanguageModes: [.v6]
)
