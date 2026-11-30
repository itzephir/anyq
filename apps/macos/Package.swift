// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AnyqMac",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "anyq-macos", targets: ["AnyqMac"])],
    targets: [.executableTarget(name: "AnyqMac")]
)
