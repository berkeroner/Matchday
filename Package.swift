// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Matchday",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Matchday", targets: ["Matchday"])
    ],
    targets: [
        .executableTarget(
            name: "Matchday",
            path: "Sources/Matchday"
        )
    ]
)
