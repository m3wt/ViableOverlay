// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ViableOverlay",
    platforms: [
        .macOS(.v14)
    ],
    dependencies: [
        .package(url: "https://github.com/tsolomko/SWCompression.git", from: "4.8.0"),
    ],
    targets: [
        .target(
            name: "ViableOverlayCore",
            path: "Sources/ViableOverlayCore"
        ),
        .executableTarget(
            name: "ViableOverlay",
            dependencies: [
                "ViableOverlayCore",
                .product(name: "SWCompression", package: "SWCompression"),
            ],
            path: "Sources/ViableOverlay",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
            ]
        ),
        .testTarget(
            name: "ViableOverlayTests",
            dependencies: ["ViableOverlayCore"],
            path: "Tests/ViableOverlayTests"
        ),
    ]
)
