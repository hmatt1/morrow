// swift-tools-version: 6.0
// Somebody's looks without a screen: from a body to a mesh, a skeleton, a pose and everything a renderer needs. Runs and is tested anywhere.
import PackageDescription

let package = Package(
    name: "MorrowBeasts",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "MorrowBeasts", targets: ["MorrowBeasts"])],
    targets: [
        .target(name: "MorrowBeasts", resources: [.process("Resources")]),
        .testTarget(name: "MorrowBeastsTests", dependencies: ["MorrowBeasts"], resources: [.process("Numbers")]),
    ]
)
