// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MilewayKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "MilewayKit", targets: ["MilewayKit"])],
    targets: [
        .target(name: "MilewayKit"),
        .testTarget(name: "MilewayKitTests", dependencies: ["MilewayKit"]),
    ]
)
