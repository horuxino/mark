// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mark",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Mark", targets: ["Mark"])
    ],
    targets: [
        .executableTarget(
            name: "Mark",
            path: "Sources/Mark",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
