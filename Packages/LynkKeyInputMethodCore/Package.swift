// swift-tools-version: 6.0
// LynkKeyInputMethodCore: the input method's helpers that need no InputMethodKit (key routing,
// cursor tracking, the in-place and underline composers, settings → engine options, host app
// lookup), kept apart from the controller so `swift test` covers them without an app bundle.

import PackageDescription

let package = Package(
    name: "LynkKeyInputMethodCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LynkKeyInputMethodCore", targets: ["LynkKeyInputMethodCore"])
    ],
    dependencies: [
        .package(path: "../LynkKeyEngine"),
        .package(path: "../LynkKeyShared"),
    ],
    targets: [
        .target(name: "LynkKeyInputMethodCore", dependencies: ["LynkKeyEngine", "LynkKeyShared"]),
        .testTarget(
            name: "LynkKeyInputMethodCoreTests",
            dependencies: ["LynkKeyInputMethodCore", "LynkKeyEngine", "LynkKeyShared"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
