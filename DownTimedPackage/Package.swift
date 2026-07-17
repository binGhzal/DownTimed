// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "DownTimedPackage",
  platforms: [
    .iOS(.v26),
    .macOS(.v14),
  ],
  products: [
    .library(
      name: "DownTimedFeature",
      targets: ["DownTimedFeature"]
    ),
    .library(
      name: "DownTimedDomain",
      targets: ["DownTimedDomain"]
    ),
    .library(
      name: "DownTimedApplication",
      targets: ["DownTimedApplication"]
    ),
    .library(
      name: "DownTimedStore",
      targets: ["DownTimedStore"]
    ),
    .library(
      name: "DownTimedCoreDataStore",
      targets: ["DownTimedCoreDataStore"]
    ),
    .library(
      name: "DownTimedTestSupport",
      targets: ["DownTimedTestSupport"]
    ),
  ],
  targets: [
    .target(
      name: "DownTimedDomain"
    ),
    .target(
      name: "DownTimedFeature",
      dependencies: [
        "DownTimedApplication",
        "DownTimedDomain",
      ]
    ),
    .target(
      name: "DownTimedApplication",
      dependencies: ["DownTimedDomain"]
    ),
    .target(
      name: "DownTimedStore",
      dependencies: [
        "DownTimedApplication",
        "DownTimedDomain",
      ]
    ),
    .target(
      name: "DownTimedCoreDataStore",
      dependencies: [
        "DownTimedApplication",
        "DownTimedDomain",
      ],
      resources: [.process("Resources")]
    ),
    .target(
      name: "DownTimedTestSupport",
      dependencies: [
        "DownTimedApplication",
        "DownTimedDomain",
      ]
    ),
    .testTarget(
      name: "DownTimedDomainTests",
      dependencies: ["DownTimedDomain"]
    ),
    .testTarget(
      name: "DownTimedFeatureTests",
      dependencies: [
        "DownTimedDomain",
        "DownTimedFeature",
        "DownTimedTestSupport",
      ]
    ),
    .testTarget(
      name: "DownTimedApplicationTests",
      dependencies: [
        "DownTimedApplication",
        "DownTimedTestSupport",
      ]
    ),
    .testTarget(
      name: "DownTimedStoreTests",
      dependencies: [
        "DownTimedApplication",
        "DownTimedDomain",
        "DownTimedStore",
      ]
    ),
    .testTarget(
      name: "DownTimedCoreDataStoreTests",
      dependencies: ["DownTimedCoreDataStore"]
    ),
  ],
  swiftLanguageModes: [.v6]
)
