// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Wakely",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Wakely", targets: ["Wakely"])
    ],
    targets: [
        .executableTarget(
            name: "Wakely",
            path: "Sources/Wakely"
        )
    ]
)
