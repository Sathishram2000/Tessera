// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Tessera",
    platforms: [.macOS(.v14)],
    targets: [.executableTarget(name: "Tessera", path: "Sources/Tessera")]
)
