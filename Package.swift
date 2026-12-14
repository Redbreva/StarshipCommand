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
    targets: [
        .target(
            name: "StarshipCommandCore",
            path: "Sources/StarshipCommandCore"
        ),
        .executableTarget(
            name: "StarshipCommandApp",
            dependencies: ["StarshipCommandCore"],
            path: "Sources/StarshipCommandApp",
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
