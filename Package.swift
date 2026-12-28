// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MacMonitor",
    platforms: [.macOS(.v26)],
    // Só a extensão de widgets, compilada pelo Xcode, usa este produto.
    products: [.library(name: "MonitorCore", targets: ["MonitorCore"])],
    targets: [
        .target(name: "MonitorCore"),
        .executableTarget(name: "MacMonitor", dependencies: ["MonitorCore"]),
        .testTarget(name: "MonitorCoreTests", dependencies: ["MonitorCore"]),
    ]
)
