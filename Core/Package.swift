// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Core",
    defaultLocalization: "en",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "RestartCore", targets: ["RestartCore"]),
        .library(name: "ServiceControl", targets: ["ServiceControl"]),
    ],
    targets: [
        .target(name: "ServiceControl"),
        .target(name: "RestartCore", dependencies: ["ServiceControl"], resources: [.process("Resources")]),
        .target(name: "TestSupport", dependencies: ["ServiceControl"], path: "Tests/TestSupport"),
        .testTarget(name: "ServiceControlTests", dependencies: ["ServiceControl", "TestSupport"]),
        .testTarget(name: "RestartCoreTests", dependencies: ["RestartCore", "TestSupport"]),
    ],
    swiftLanguageModes: [.v6]
)
