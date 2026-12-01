// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "foley",
    platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
    products: [.library(name: "Foley", targets: ["Foley"])],
    dependencies: [
        .package(url: "https://github.com/rule-codes/acoustics", branch: "main"),
        .package(url: "https://github.com/rule-codes/acoustics-plate", branch: "main"),
        .package(url: "https://github.com/rule-codes/acoustics-resonator", branch: "main"),
        .package(url: "https://github.com/rule-codes/acoustics-striker", branch: "main"),
        .package(url: "https://github.com/rule-codes/acoustics-turbulence", branch: "main"),
        .package(url: "https://github.com/rule-codes/complex", branch: "main"),
        .package(url: "https://github.com/rule-codes/contact", branch: "main"),
        .package(url: "https://github.com/rule-codes/decay", branch: "main"),
        .package(url: "https://github.com/rule-codes/frequency", branch: "main"),
        .package(url: "https://github.com/rule-codes/loss", branch: "main"),
        .package(url: "https://github.com/rule-codes/mass", branch: "main"),
        .package(url: "https://github.com/rule-codes/mesh", branch: "main"),
        .package(url: "https://github.com/rule-codes/modulus", branch: "main"),
        .package(url: "https://github.com/rule-codes/numeric", branch: "main"),
        .package(url: "https://github.com/rule-codes/strain", branch: "main"),
        .package(url: "https://github.com/rule-codes/pressure", branch: "main"),
        .package(url: "https://github.com/rule-codes/threefry", branch: "main"),
        .package(url: "https://github.com/rule-codes/velocity", branch: "main"),
    ],
    targets: [
        .target(
            name: "Foley",
            dependencies: [
                .product(name: "Acoustics", package: "acoustics"),
                .product(name: "Acoustics Plate", package: "acoustics-plate"),
                .product(name: "Acoustics Resonator", package: "acoustics-resonator"),
                .product(name: "Acoustics Striker", package: "acoustics-striker"),
                .product(name: "Acoustics Turbulence", package: "acoustics-turbulence"),
                .product(name: "Complex", package: "complex"),
                .product(name: "Contact", package: "contact"),
                .product(name: "Decay", package: "decay"),
                .product(name: "Frequency", package: "frequency"),
                .product(name: "Loss", package: "loss"),
                .product(name: "Mass", package: "mass"),
                .product(name: "Mesh", package: "mesh"),
                .product(name: "Modulus", package: "modulus"),
                .product(name: "Numeric", package: "numeric"),
                .product(name: "Strain", package: "strain"),
                .product(name: "Pressure", package: "pressure"),
                .product(name: "Threefry", package: "threefry"),
                .product(name: "Velocity", package: "velocity"),
            ]
        ),
        .testTarget(
            name: "Foley Tests",
            dependencies: [
                .target(name: "Foley")
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
