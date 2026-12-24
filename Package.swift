// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "StarshipCommand",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "StarshipCommandCore", targets: ["StarshipCommandCore"]),
        .executable(name: "StarshipCommandApp", targets: ["StarshipCommandApp"])
    ],
    dependencies: [
        .package(url: "https://github.com/Redbreva/BBCGameKit.git", from: "1.4.0"),
    ],
    targets: [
        .target(
            name: "StarshipCommandCore",
            path: "Sources/StarshipCommandCore"
        ),
        .executableTarget(
            name: "StarshipCommandApp",
            dependencies: [
                "StarshipCommandCore",
                .product(name: "BBCAppShell", package: "BBCGameKit"),
                .product(name: "BBCController", package: "BBCGameKit"),
                .product(name: "BBCFrame", package: "BBCGameKit"),
                .product(name: "BBCIconMask", package: "BBCGameKit"),
            ],
            path: "Sources/StarshipCommandApp",
            resources: [.copy("Resources")],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("GameController"),
                .linkedFramework("CoreHaptics")
            ]
        ),
        .testTarget(
            name: "StarshipCommandCoreTests",
            dependencies: ["StarshipCommandCore"],
            path: "Tests/StarshipCommandCoreTests"
        )
    ]
)
