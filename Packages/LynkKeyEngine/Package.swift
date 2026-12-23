// swift-tools-version: 6.0
// LynkKeyEngine: pure Swift Vietnamese input engine.
// Rule (CLAUDE.md, D10): sources in this package must not import Foundation or AppKit.

import PackageDescription

let package = Package(
    name: "LynkKeyEngine",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LynkKeyEngine", targets: ["LynkKeyEngine"])
    ],
    targets: [
        .target(name: "LynkKeyEngine"),
        .testTarget(name: "LynkKeyEngineTests", dependencies: ["LynkKeyEngine"]),
    ],
    swiftLanguageModes: [.v6]
)
