// swift-tools-version:5.9
import PackageDescription

var products: [Product] = [
    .library(name: "BedtimeCore", targets: ["BedtimeCore"]),
]

var targets: [Target] = [
    // Pure Foundation: rules, schedules, fades, overrides, colour maths. Builds and tests on Linux too.
    .target(name: "BedtimeCore"),
    .testTarget(name: "BedtimeCoreTests", dependencies: ["BedtimeCore"]),
]

#if os(macOS)
// The menu bar app itself (CoreAudio, CoreGraphics, SwiftUI). macOS only.
products.append(.executable(name: "Bedtime", targets: ["Bedtime"]))
targets.append(.executableTarget(name: "Bedtime", dependencies: ["BedtimeCore"]))
#endif

let package = Package(
    name: "Bedtime",
    platforms: [.macOS(.v14)],
    products: products,
    targets: targets
)
