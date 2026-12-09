// swift-tools-version: 6.2
// Pure business rules for LASEN Stock Control. No Firebase, no UI.
// Everything here is unit-tested with `swift test` (see Tests/).
import PackageDescription

let package = Package(
    name: "LasenCore",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "LasenCore", targets: ["LasenCore"]),
    ],
    targets: [
        .target(name: "LasenCore"),
        .testTarget(name: "LasenCoreTests", dependencies: ["LasenCore"]),
    ]
)
