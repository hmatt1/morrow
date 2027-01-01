// swift-tools-version: 6.0
// The simulation that lets a creature live: no screen, none of Apple's frameworks. It lives the same lives as `simulation/` in Python.
import PackageDescription

let package = Package(
    name: "MorrowLife",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "MorrowLife", targets: ["Living", "Definitions"])],
    targets: [
        // Life itself. It needs nothing but the standard library.
        .target(name: "Living"),
        // The files it is lived by.
        .target(name: "Definitions", dependencies: ["Living"], resources: [.copy("Resources")]),
        // Lives recorded lives from the command line, to compare and to measure.
        .executableTarget(name: "lived", dependencies: ["Living"]),
        .testTarget(name: "LivingTests", dependencies: ["Living", "Definitions"], resources: [.copy("Golden")]),
    ]
)
