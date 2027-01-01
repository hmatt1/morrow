// swift-tools-version: 6.0
// What the app knows without a screen: the border to life, hands and words, pages, land, wind, light, camera, sound, saves. Runs and is tested anywhere.
import PackageDescription

let package = Package(
    name: "MorrowCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "MorrowCore", targets: ["MorrowCore"])],
    dependencies: [.package(path: "../Beasts")],
    targets: [
        .target(name: "MorrowCore", dependencies: [.product(name: "MorrowBeasts", package: "Beasts")], resources: [.process("Resources")]),
        .testTarget(name: "MorrowCoreTests", dependencies: ["MorrowCore"], resources: [.process("numbers.json"), .process("Numbers")]),
    ]
)
