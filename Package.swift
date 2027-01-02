// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "w3c-png",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "W3C PNG", targets: ["W3C PNG"]),
        .library(name: "W3C PNG Test Support", targets: ["W3C PNG Test Support"]),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/w3c-publications", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/standard-library-extensions",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/crc", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-1950", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/binary",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/byte",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/ordinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/raster", branch: "main"),
        .package(url: "https://github.com/rule-codes/w3c-compositing", branch: "main"),
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"]),
    ],
    targets: [
        .target(
            name: "W3C PNG",
            dependencies: [
                .product(name: "W3C", package: "w3c-publications"),
                .product(
                    name: "Standard Library Extensions",
                    package: "standard-library-extensions"
                ),
                .product(name: "CRC", package: "crc"),
                .product(name: "IETF RFC 1950", package: "ietf-rfc-1950"),
                .product(
                    name: "Binary",
                    package: "binary"
                ),
                .product(name: "Byte", package: "byte"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Raster", package: "raster"),
                .product(name: "Product Macro", package: "product"),
            ]
        ),
        .target(
            name: "W3C PNG Test Support",
            dependencies: [
                .target(name: "W3C PNG"),
                .product(name: "W3C", package: "w3c-publications"),
            ],
            path: "Tests/Support"
        ),
        .testTarget(
            name: "W3C PNG Tests",
            dependencies: [
                .target(name: "W3C PNG"),
                .target(name: "W3C PNG Test Support"),
                .product(name: "W3C", package: "w3c-publications"),
                .product(name: "CRC", package: "crc"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Raster", package: "raster"),
                .product(name: "W3C Compositing", package: "w3c-compositing"),
            ],
            resources: [.copy("Fixtures")]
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
