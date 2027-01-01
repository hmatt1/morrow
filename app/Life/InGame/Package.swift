// swift-tools-version: 6.0
// Where life meets the game: fills `Life` of app/Core with `Household` of app/Life. It is a package of its own, so that life itself never needs
// anything of the app, and can be built and tested while that changes.
import PackageDescription

let package = Package(
    name: "MorrowLifeInGame",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "LivingInGame", targets: ["LivingInGame"]), .library(name: "Playing", targets: ["Playing"])],
    dependencies: [.package(name: "MorrowLife", path: ".."), .package(name: "MorrowCore", path: "../../Core"), .package(name: "MorrowBeasts", path: "../../Beasts")],
    targets: [
        .target(name: "LivingInGame", dependencies: [.product(name: "MorrowLife", package: "MorrowLife"), .product(name: "MorrowCore", package: "MorrowCore"), .product(name: "MorrowBeasts", package: "MorrowBeasts")]),
        // Somebody who plays, for tests and app/tools/game.mjs. The app knows nothing of it.
        .target(name: "Playing", dependencies: ["LivingInGame"]),
        .testTarget(name: "LivingInGameTests", dependencies: ["LivingInGame", "Playing", .product(name: "MorrowLife", package: "MorrowLife")]),
    ]
)
