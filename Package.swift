// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "Oncepath",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "Core", targets: ["Core"]),
        .library(name: "MacPorts", targets: ["MacPorts"]),
        .executable(name: "Oncepath", targets: ["Oncepath"]),
    ],
    targets: [
        .target(name: "Core"),
        .target(name: "MacPorts", dependencies: ["Core"]),
        .executableTarget(name: "Oncepath", dependencies: ["Core", "MacPorts"]),
        .target(name: "TestSupport", dependencies: ["Core"], path: "Tests/Support"),
        .testTarget(name: "CoreTests", dependencies: ["Core", "TestSupport"]),
        .testTarget(name: "MacPortsTests", dependencies: ["MacPorts", "TestSupport"]),
        .testTarget(name: "OncepathTests", dependencies: ["Oncepath", "TestSupport"]),
    ],
    swiftLanguageModes: [.v6]
)
