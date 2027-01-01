// swift-tools-version: 6.0
// How two homes meet. MorrowFriends knows no screen and no radio, and is tested anywhere. MorrowNearby brings two iPhones together, and is
// empty wherever there is no Network framework. README.md says what a player goes through and what the app has to call.
import PackageDescription

let package = Package(
    name: "MorrowFriends",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "MorrowFriends", targets: ["MorrowFriends"]), .library(name: "MorrowNearby", targets: ["MorrowNearby"]), .library(name: "MorrowStandInMind", targets: ["MorrowStandInMind"])],
    targets: [
        .target(name: "MorrowFriends", resources: [.process("Resources")]),
        .target(name: "MorrowNearby", dependencies: ["MorrowFriends"]),
        // Who stands in for life in tests and pictures. Not part of the app.
        .target(name: "MorrowStandInMind", dependencies: ["MorrowFriends"]),
        .testTarget(name: "MorrowFriendsTests", dependencies: ["MorrowFriends", "MorrowStandInMind"], resources: [.process("Golden")]),
        .testTarget(name: "MorrowNearbyTests", dependencies: ["MorrowNearby", "MorrowFriends", "MorrowStandInMind"]),
    ]
)
