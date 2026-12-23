// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "engine", platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../../Packages/LynkKeyEngine")],
    targets: [
        .executableTarget(
            name: "engine",
            dependencies: [.product(name: "LynkKeyEngine", package: "LynkKeyEngine")])
    ])
