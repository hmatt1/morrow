// swift-tools-version: 6.0
// Where life meets the game: fills `Life` of app/Core with `Household` of app/Life. It is a package of its own, so that life itself never needs
// anything of the app, and can be built and tested while that changes.
import PackageDescription

let package = Package(
    name: "MorrowLifeInGame",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "LivingInGame", targets: ["LivingInGame"])],
    dependencies: [.package(name: "MorrowLife", path: ".."), .package(name: "MorrowCore", path: "../../Core")],
    targets: [
        .target(name: "LivingInGame", dependencies: [.product(name: "MorrowLife", package: "MorrowLife"), .product(name: "MorrowCore", package: "MorrowCore")]),
        .testTarget(name: "LivingInGameTests", dependencies: ["LivingInGame"]),
    ]
)
