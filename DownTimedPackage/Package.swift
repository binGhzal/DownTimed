// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "DownTimedPackage",
  defaultLocalization: "en",
  platforms: [
    .iOS(.v26),
    .macOS(.v14),
  ],
  products: [
    .executable(
      name: "DownTimedTraceabilityValidator",
      targets: ["DownTimedTraceabilityValidator"]
    ),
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
      ],
      resources: [.process("Resources")]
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
    .target(
      name: "DownTimedReleaseValidation"
    ),
    .executableTarget(
      name: "DownTimedTraceabilityValidator",
      dependencies: ["DownTimedReleaseValidation"]
    ),
    .testTarget(
      name: "DownTimedDomainTests",
      dependencies: ["DownTimedDomain"]
    ),
    .testTarget(
      name: "DownTimedFeatureTests",
      dependencies: [
        "DownTimedApplication",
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
    .testTarget(
      name: "DownTimedProjectStructureTests"
    ),
    .testTarget(
      name: "DownTimedReleaseValidationTests",
      dependencies: ["DownTimedReleaseValidation"]
    ),
  ],
  swiftLanguageModes: [.v6]
)
