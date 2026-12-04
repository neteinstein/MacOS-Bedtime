// swift-tools-version:5.9
import PackageDescription

var products: [Product] = [
    .library(name: "WindDownCore", targets: ["WindDownCore"]),
]

var targets: [Target] = [
    // Pure Foundation: rules, schedules, fades, overrides, colour maths. Builds and tests on Linux too.
    .target(name: "WindDownCore"),
    .testTarget(name: "WindDownCoreTests", dependencies: ["WindDownCore"]),
]

#if os(macOS)
// The menu bar app itself (CoreAudio, CoreGraphics, SwiftUI). macOS only.
products.append(.executable(name: "WindDown", targets: ["WindDown"]))
targets.append(.executableTarget(name: "WindDown", dependencies: ["WindDownCore"]))
#endif

let package = Package(
    name: "WindDown",
    platforms: [.macOS(.v14)],
    products: products,
    targets: targets
)
