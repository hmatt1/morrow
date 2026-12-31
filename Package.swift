// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Morrow",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "LifeOntology", targets: ["LifeOntology"])
    ],
    targets: [
        .target(name: "LifeOntology"),
        .testTarget(name: "LifeOntologyTests", dependencies: ["LifeOntology"]),
    ]
)
