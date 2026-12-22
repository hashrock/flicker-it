// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "flicker-it",
    platforms: [.macOS("15.2")],
    targets: [
        .target(name: "FlickerCore"),
        .target(name: "FlickerCapture", dependencies: ["FlickerCore"]),
        .executableTarget(name: "flicker-analyze", dependencies: ["FlickerCore"]),
        .executableTarget(name: "FlickerApp", dependencies: ["FlickerCore", "FlickerCapture"]),
        .testTarget(
            name: "FlickerCoreTests", dependencies: ["FlickerCore"], resources: [.copy("Fixtures")]),
    ]
)
