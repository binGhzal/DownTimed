// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DownTimedPackage",
    platforms: [.iOS(.v26)],
    products: [
        .library(
            name: "DownTimedFeature",
            targets: ["DownTimedFeature"]
        ),
        .library(
            name: "DownTimedDomain",
            targets: ["DownTimedDomain"]
        ),
    ],
    targets: [
        .target(
            name: "DownTimedDomain"
        ),
        .target(
            name: "DownTimedFeature",
            dependencies: ["DownTimedDomain"]
        ),
        .testTarget(
            name: "DownTimedDomainTests",
            dependencies: ["DownTimedDomain"]
        ),
        .testTarget(
            name: "DownTimedFeatureTests",
            dependencies: [
                "DownTimedFeature"
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
