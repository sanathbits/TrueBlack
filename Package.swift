// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TrueBlack",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "TrueBlack",
            path: "Sources/TrueBlack"
        )
    ]
)
