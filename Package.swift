// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Sub2APIStatus",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Sub2APIStatus", targets: ["Sub2APIStatus"])
    ],
    targets: [
        .executableTarget(name: "Sub2APIStatus"),
        .testTarget(name: "Sub2APIStatusTests", dependencies: ["Sub2APIStatus"])
    ]
)
