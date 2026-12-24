// swift-tools-version: 6.0
// LynkKeyRefine: what Lynk Key asks an AI service, how, and the list of changes it shows.
// Only the refine helper links it, which alone goes online for AI and holds the keys;
// the input method never does (N2).

import PackageDescription

/// Code that needs a framework of Apple is in `Mac`; the rest also builds on Windows (D1).
#if os(macOS)
    let macOnly: [String] = []
#else
    let macOnly = ["Mac"]
#endif

let package = Package(
    name: "LynkKeyRefine",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LynkKeyRefine", targets: ["LynkKeyRefine"])
    ],
    dependencies: [.package(path: "../LynkKeyShared")],
    targets: [
        .target(
            name: "LynkKeyRefine",
            dependencies: [
                "LynkKeyShared", .target(name: "CWinHTTP", condition: .when(platforms: [.windows])),
            ], exclude: macOnly),
        .target(
            name: "CWinHTTP",
            linkerSettings: [.linkedLibrary("winhttp", .when(platforms: [.windows]))]),
        .testTarget(
            name: "LynkKeyRefineTests", dependencies: ["LynkKeyRefine", "LynkKeyShared"],
            exclude: macOnly),
    ],
    swiftLanguageModes: [.v6]
)
