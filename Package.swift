// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "ShipNextKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "ShipNextKit", targets: ["ShipNextKit"])],
    targets: [
        .target(name: "ShipNextKit", resources: [.process("Resources")]),
        .testTarget(name: "ShipNextKitTests", dependencies: ["ShipNextKit"]),
    ]
)
