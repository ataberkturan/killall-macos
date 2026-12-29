// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Core",
    defaultLocalization: "en",
    platforms: [.macOS(.v26)],
    products: [.library(name: "RestartCore", targets: ["RestartCore"])],
    targets: [
        .target(name: "RestartCore", resources: [.process("Resources")]),
        .testTarget(name: "RestartCoreTests", dependencies: ["RestartCore"]),
    ],
    swiftLanguageModes: [.v6]
)
