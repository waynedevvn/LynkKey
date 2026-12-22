// swift-tools-version: 6.0
// DauRefine: what Dấu asks an AI tool, how it runs them, and the list of changes it shows.
// The refine helper runs the tools and the host app lists them; the input method never links it:
// it starts no tool and never goes online (N2).

import PackageDescription

let package = Package(
    name: "DauRefine",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "DauRefine", targets: ["DauRefine"])
    ],
    dependencies: [.package(path: "../DauShared")],
    targets: [
        .target(name: "DauRefine", dependencies: ["DauShared"]),
        .testTarget(name: "DauRefineTests", dependencies: ["DauRefine", "DauShared"]),
    ],
    swiftLanguageModes: [.v6]
)
