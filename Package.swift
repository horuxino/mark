// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MarkTilo",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MarkTilo", targets: ["MarkTilo"])
    ],
    targets: [
        .executableTarget(
            name: "MarkTilo",
            path: "Sources/Mark",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
