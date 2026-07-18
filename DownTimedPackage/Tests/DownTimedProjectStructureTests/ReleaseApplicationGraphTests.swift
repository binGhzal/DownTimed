#if os(macOS)
  import Foundation
  import Testing

  @Suite("Release application graph")
  struct ReleaseApplicationGraphTests {
    @Test
    func productionApplicationLinksOnlyApprovedProducts() throws {
      let repository = try RepositoryLayout.locate()
      let project = try XcodeProject.load(from: repository.projectFile)
      let production = try project.nativeTarget(named: "DownTimed")
      let expected = Set(["DownTimedCoreDataStore", "DownTimedFeature"])

      #expect(try project.packageProductNames(for: production) == expected)
      #expect(try project.frameworkProductNames(for: production) == expected)
    }

    @Test
    func uiTestsUseAnIsolatedNonShippingHost() throws {
      let repository = try RepositoryLayout.locate()
      let project = try XcodeProject.load(from: repository.projectFile)
      let production = try project.nativeTarget(named: "DownTimed")
      let host = try project.nativeTarget(named: "DownTimedUITestHost")
      let uiTests = try project.nativeTarget(named: "DownTimedUITests")
      let expectedHostProducts = Set([
        "DownTimedFeature",
        "DownTimedStore",
        "DownTimedTestSupport",
      ])

      #expect(try project.packageProductNames(for: host) == expectedHostProducts)
      #expect(try project.frameworkProductNames(for: host) == expectedHostProducts)
      #expect(try project.dependentTargetIDs(for: uiTests) == Set([host.id]))
      #expect(try project.testTargetID(for: uiTests) == host.id)
      #expect(try project.buildSettingValues("SKIP_INSTALL", for: host) == Set(["YES"]))
      #expect(
        try project.buildSettingValues("SWIFT_ACTIVE_COMPILATION_CONDITIONS", for: host)
          .allSatisfy {
            $0.split(whereSeparator: \.isWhitespace).contains("DOWNTIMED_UI_TEST_HOST")
          }
      )
      #expect(
        try project.buildSettingValues(
          "SWIFT_ACTIVE_COMPILATION_CONDITIONS",
          for: production
        ).allSatisfy { !$0.contains("DOWNTIMED_UI_TEST_HOST") }
      )
      #expect(try repository.testTargetName() == "DownTimedUITestHost")
      #expect(try repository.variableExpansionTargetID() == host.id)
    }

    @Test
    func shippingCompositionUITestsUseProductionWithoutFixtureLinkage() throws {
      let repository = try RepositoryLayout.locate()
      let project = try XcodeProject.load(from: repository.projectFile)
      let production = try project.nativeTarget(named: "DownTimed")
      let shippingUITests = try project.nativeTarget(named: "DownTimedShippingUITests")

      #expect(try project.packageProductNames(for: shippingUITests).isEmpty)
      #expect(try project.frameworkProductNames(for: shippingUITests).isEmpty)
      #expect(try project.dependentTargetIDs(for: shippingUITests) == Set([production.id]))
      #expect(try project.testTargetID(for: shippingUITests) == production.id)
      #expect(try project.configurationNames(for: shippingUITests) == Set(["ShippingUITest"]))
      #expect(
        try repository.xcconfigValue(
          "PRODUCT_BUNDLE_IDENTIFIER",
          at: "Config/ShippingUITestApp.xcconfig"
        ) == "app.bizarre.downtimed.shippinguitest"
      )
      #expect(
        try repository.xcconfigValue(
          "PRODUCT_BUNDLE_IDENTIFIER",
          at: "Config/ShippingUITests.xcconfig"
        ) == "app.bizarre.downtimed.shippinguitests"
      )
      #expect(
        try repository.xcconfigValue(
          "TEST_TARGET_NAME",
          at: "Config/ShippingUITests.xcconfig"
        ) == "DownTimed"
      )
      #expect(
        try repository.xcconfigValue(
          "SUPPORTED_PLATFORMS",
          at: "Config/ShippingUITests.xcconfig"
        ) == "iphoneos iphonesimulator"
      )
      #expect(
        try repository.variableExpansionTargetID(
          in: "DownTimed/DownTimedShippingUI.xctestplan"
        ) == production.id
      )
      #expect(
        try repository.testTargetIDs(
          in: "DownTimed/DownTimedShippingUI.xctestplan"
        ) == Set([shippingUITests.id])
      )

      let scheme = try String(
        contentsOf: repository.root.appending(
          path: "DownTimed.xcodeproj/xcshareddata/xcschemes/DownTimed-Shipping-UI.xcscheme"
        ),
        encoding: .utf8
      )
      #expect(scheme.contains("buildConfiguration = \"ShippingUITest\""))
      #expect(scheme.contains("BlueprintIdentifier = \"\(production.id)\""))
      #expect(scheme.contains("container:DownTimed/DownTimedShippingUI.xctestplan"))
      #expect(!scheme.contains("DownTimedUITestHost"))
    }

    @Test
    func readmeReleaseValidationExampleSuppliesRequiredInputs() throws {
      let repository = try RepositoryLayout.locate()
      let readme = try String(
        contentsOf: repository.root.appending(path: "README.md"),
        encoding: .utf8
      )
      let invocationStart = try #require(
        readme.range(of: "scripts/validate-release.sh \\\n")
      )
      let invocationTail = readme[invocationStart.lowerBound...]
      let invocationEnd = try #require(invocationTail.range(of: "\n```"))
      let invocation = invocationTail[..<invocationEnd.lowerBound]

      #expect(invocation.contains("--validation-mode development"))
      #expect(invocation.contains("--evidence-directory"))
    }

    @Test
    func releaseValidationEntrypointBuildsAnExplicitSerialOfflinePlan() throws {
      let repository = try RepositoryLayout.locate()
      let script = repository.root.appending(path: "scripts/validate-release.sh")
      let evidenceDirectory = "/tmp/DownTimedReleaseValidation-Evidence"

      #expect(FileManager.default.isExecutableFile(atPath: script.path))

      let standardOutput = Pipe()
      let standardError = Pipe()
      let process = Process()
      process.executableURL = script
      process.arguments = [
        "--dry-run",
        "--validation-mode", "development",
        "--developer-dir", "/Applications/Validation-Xcode.app/Contents/Developer",
        "--workspace", repository.root.appending(path: "DownTimed.xcworkspace").path,
        "--ci-scheme", "DownTimed-CI",
        "--ci-test-plan", "DownTimed",
        "--shipping-scheme", "DownTimed-Shipping-UI",
        "--shipping-test-plan", "DownTimedShippingUI",
        "--destination", "platform=iOS Simulator,id=VALIDATION-SIMULATOR",
        "--evidence-directory", evidenceDirectory,
      ]
      process.standardOutput = standardOutput
      process.standardError = standardError

      try process.run()
      process.waitUntilExit()

      let output = String(
        decoding: standardOutput.fileHandleForReading.readDataToEndOfFile(),
        as: UTF8.self
      )
      let errorOutput = String(
        decoding: standardError.fileHandleForReading.readDataToEndOfFile(),
        as: UTF8.self
      )
      let traceabilityStage = try #require(
        output.range(of: "[1/4] Product 08 traceability")
      )
      let hostStage = try #require(output.range(of: "[2/4] Host package tests"))
      let workspaceStage = try #require(output.range(of: "[3/4] DownTimed-CI workspace tests"))
      let shippingStage = try #require(output.range(of: "[4/4] Shipping UI workspace tests"))

      #expect(process.terminationStatus == 0, Comment(rawValue: errorOutput))
      #expect(traceabilityStage.lowerBound < hostStage.lowerBound)
      #expect(hostStage.lowerBound < workspaceStage.lowerBound)
      #expect(workspaceStage.lowerBound < shippingStage.lowerBound)
      #expect(output.contains("swift run"))
      #expect(output.contains("DownTimedTraceabilityValidator"))
      #expect(output.contains("--manifest Documentation/Release/V1TestTraceability.json"))
      #expect(output.contains("--mode development"))
      #expect(output.contains("swift test"))
      #expect(output.contains("--package-path"))
      #expect(output.contains("--no-parallel"))
      #expect(output.contains("--jobs 1"))
      #expect(output.contains("--disable-prefetching"))
      #expect(output.contains("--disable-automatic-resolution"))
      #expect(output.contains("-workspace \(repository.root.path)/DownTimed.xcworkspace"))
      #expect(output.contains("-scheme DownTimed-CI -testPlan DownTimed"))
      #expect(
        output.contains("-scheme DownTimed-Shipping-UI -testPlan DownTimedShippingUI")
      )
      #expect(
        output.contains("-resultBundlePath \(evidenceDirectory)/DownTimed-CI.xcresult")
      )
      #expect(
        output.contains(
          "-resultBundlePath \(evidenceDirectory)/DownTimed-Shipping-UI.xcresult"
        )
      )
      #expect(
        output.contains(
          "xcresulttool get test-results summary --path "
            + "\(evidenceDirectory)/DownTimed-CI.xcresult --compact --schema-version 0.4.0"
        )
      )
      #expect(
        output.contains(
          "xcresulttool get test-results summary --path "
            + "\(evidenceDirectory)/DownTimed-Shipping-UI.xcresult --compact "
            + "--schema-version 0.4.0"
        )
      )
      #expect(output.contains("> \(evidenceDirectory)/DownTimed-CI-summary.json"))
      #expect(
        output.contains(
          "> \(evidenceDirectory)/DownTimed-Shipping-UI-summary.json"
        )
      )
      #expect(
        output.components(separatedBy: "-parallel-testing-enabled NO").count - 1 == 2
      )
      #expect(output.components(separatedBy: "-jobs 1").count - 1 == 4)
      #expect(
        output.components(separatedBy: "-disableAutomaticPackageResolution").count - 1
          == 2
      )
      #expect(
        output.components(separatedBy: "-onlyUsePackageVersionsFromResolvedFile").count - 1
          == 2
      )
      #expect(output.components(separatedBy: "-skipPackageUpdates").count - 1 == 2)
      #expect(output.components(separatedBy: "-resultBundleVersion 3").count - 1 == 2)
      #expect(output.components(separatedBy: "CODE_SIGNING_ALLOWED=NO").count - 1 == 2)
    }

    @Test
    func failingCIStillPublishesItsSummaryAndStopsBeforeShipping() throws {
      let repository = try RepositoryLayout.locate()
      let result = try runReleaseValidationFailureScenario(
        repository: repository,
        testStatus: 37,
        summaryStatus: 0
      )
      let summaryData = try #require(result.ciSummary)
      let summary = try #require(
        JSONSerialization.jsonObject(with: summaryData) as? [String: Any]
      )

      #expect(result.terminationStatus == 37)
      #expect(summary["result"] as? String == "Failed")
      #expect(summary["failedTests"] as? Int == 1)
      #expect(result.xcodebuildLog.contains("-scheme DownTimed-CI"))
      #expect(!result.xcodebuildLog.contains("DownTimed-Shipping-UI"))
      #expect(!result.standardOutput.contains("[4/4] Shipping UI workspace tests"))
      #expect(result.evidenceEntries.contains("DownTimed-CI.xcresult"))
      #expect(result.evidenceEntries.contains("DownTimed-CI-summary.json"))
      #expect(!result.evidenceEntries.contains("DownTimed-Shipping-UI.xcresult"))
    }

    @Test
    func failingCIRemainsAuthoritativeWhenSummaryGenerationFails() throws {
      let repository = try RepositoryLayout.locate()
      let result = try runReleaseValidationFailureScenario(
        repository: repository,
        testStatus: 37,
        summaryStatus: 29
      )

      #expect(result.terminationStatus == 37)
      #expect(result.ciSummary == nil)
      #expect(result.standardError.contains("fake xcresulttool failure"))
      #expect(result.standardError.contains("could not summarize result bundle"))
      #expect(result.xcodebuildLog.contains("-scheme DownTimed-CI"))
      #expect(!result.xcodebuildLog.contains("DownTimed-Shipping-UI"))
      #expect(!result.standardOutput.contains("[4/4] Shipping UI workspace tests"))
      #expect(
        result.evidenceEntries.allSatisfy {
          !$0.contains("DownTimed-CI-summary.json.tmp")
        }
      )
    }

    @Test
    func productionPrivacyManifestDeclaresOnlyVerifiedCurrentBehavior() throws {
      let repository = try RepositoryLayout.locate()
      let data = try Data(contentsOf: repository.privacyManifest)
      var format = PropertyListSerialization.PropertyListFormat.xml
      let manifest = try #require(
        PropertyListSerialization.propertyList(
          from: data,
          options: [],
          format: &format
        ) as? [String: Any]
      )
      let accessedAPIs = try #require(
        manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]]
      )
      let fileTimestamp = try #require(accessedAPIs.first)
      let collectedDataTypes = try #require(
        manifest["NSPrivacyCollectedDataTypes"] as? [Any]
      )

      #expect(accessedAPIs.count == 1)
      #expect(
        fileTimestamp["NSPrivacyAccessedAPIType"] as? String
          == "NSPrivacyAccessedAPICategoryFileTimestamp"
      )
      #expect(
        fileTimestamp["NSPrivacyAccessedAPITypeReasons"] as? [String]
          == ["C617.1"]
      )
      #expect(collectedDataTypes.isEmpty)
      #expect(manifest["NSPrivacyTracking"] as? Bool == false)
      #expect(manifest["NSPrivacyTrackingDomains"] as? [String] == [])
    }

    @Test
    func shippingFeatureContainsNoShellPlaceholderSheet() throws {
      let repository = try RepositoryLayout.locate()
      let featureSources = repository.root.appending(
        path: "DownTimedPackage/Sources/DownTimedFeature"
      )
      let enumerator = try #require(
        FileManager.default.enumerator(
          at: featureSources,
          includingPropertiesForKeys: nil
        )
      )
      var matches: [String] = []

      while let file = enumerator.nextObject() as? URL {
        guard file.pathExtension == "swift" else { continue }
        let source = try String(contentsOf: file, encoding: .utf8)
        if source.contains("ShellPlaceholderSheet") {
          matches.append(file.path)
        }
      }

      #expect(matches.isEmpty)
    }

    @Test
    func sampleArtworkUsesProductionExcludedUITestCatalog() throws {
      let repository = try RepositoryLayout.locate()
      let project = try XcodeProject.load(from: repository.projectFile)
      let production = try project.nativeTarget(named: "DownTimed")
      let host = try project.nativeTarget(named: "DownTimedUITestHost")
      let sampleArtwork = [
        "copper-sky",
        "harbor-of-paper-suns",
        "mosslight-circuit",
        "northbound-static",
      ]
      let productionExceptions = try project.membershipExceptions(
        forSynchronizedRootPath: "DownTimed",
        target: production
      )
      let hostExceptions = try project.membershipExceptions(
        forSynchronizedRootPath: "DownTimed",
        target: host
      )

      #expect(productionExceptions.contains("UITestAssets.xcassets"))
      #expect(!hostExceptions.contains("UITestAssets.xcassets"))
      #expect(
        FileManager.default.fileExists(
          atPath: repository.root.appending(
            path: "DownTimed/UITestAssets.xcassets/Contents.json"
          ).path
        )
      )

      for name in sampleArtwork {
        #expect(
          FileManager.default.fileExists(
            atPath: repository.root.appending(
              path: "DownTimed/UITestAssets.xcassets/\(name).imageset/artwork.png"
            ).path
          )
        )
        #expect(
          !FileManager.default.fileExists(
            atPath: repository.root.appending(
              path: "DownTimed/Assets.xcassets/\(name).imageset"
            ).path
          )
        )
      }
    }
  }

  private struct ReleaseValidationFailureResult {
    let terminationStatus: Int32
    let standardOutput: String
    let standardError: String
    let xcodebuildLog: String
    let ciSummary: Data?
    let evidenceEntries: Set<String>
  }

  private func runReleaseValidationFailureScenario(
    repository: RepositoryLayout,
    testStatus: Int32,
    summaryStatus: Int32
  ) throws -> ReleaseValidationFailureResult {
    let fileManager = FileManager.default
    let temporaryRoot = fileManager.temporaryDirectory.appending(
      path: "DownTimedReleaseValidationTests-\(UUID().uuidString)"
    )
    defer {
      do {
        try fileManager.removeItem(at: temporaryRoot)
      } catch {
        Issue.record("Failed to remove release-validation fixture: \(error)")
      }
    }

    let developerDirectory = temporaryRoot.appending(path: "Developer")
    let swiftDirectory = developerDirectory.appending(
      path: "Toolchains/XcodeDefault.xctoolchain/usr/bin"
    )
    let developerBinDirectory = developerDirectory.appending(path: "usr/bin")
    let evidenceDirectory = temporaryRoot.appending(path: "evidence")
    let xcodebuildLog = temporaryRoot.appending(path: "xcodebuild.log")

    try fileManager.createDirectory(
      at: swiftDirectory,
      withIntermediateDirectories: true
    )
    try fileManager.createDirectory(
      at: developerBinDirectory,
      withIntermediateDirectories: true
    )
    try writeExecutable(
      """
      #!/bin/bash
      set -euo pipefail
      exit 0
      """,
      to: swiftDirectory.appending(path: "swift")
    )
    try writeExecutable(
      """
      #!/bin/bash
      set -euo pipefail

      printf 'xcodebuild' >> "${DOWNTIMED_FAKE_XCODEBUILD_LOG:?}"
      printf ' %s' "$@" >> "${DOWNTIMED_FAKE_XCODEBUILD_LOG:?}"
      printf '\n' >> "${DOWNTIMED_FAKE_XCODEBUILD_LOG:?}"

      result_bundle=''
      while [[ $# -gt 0 ]]; do
        case "$1" in
          -resultBundlePath)
            result_bundle=$2
            shift 2
            ;;
          *)
            shift
            ;;
        esac
      done

      [[ -n "$result_bundle" ]] || exit 90
      mkdir -p "$result_bundle"
      exit "${DOWNTIMED_FAKE_XCODEBUILD_STATUS:?}"
      """,
      to: developerBinDirectory.appending(path: "xcodebuild")
    )
    try writeExecutable(
      """
      #!/bin/bash
      set -euo pipefail

      if [[ "${DOWNTIMED_FAKE_SUMMARY_STATUS:?}" -ne 0 ]]; then
        printf 'fake xcresulttool failure\n' >&2
        exit "${DOWNTIMED_FAKE_SUMMARY_STATUS:?}"
      fi
      printf '{"result":"Failed","failedTests":1}\n'
      """,
      to: developerBinDirectory.appending(path: "xcresulttool")
    )

    let standardOutput = Pipe()
    let standardError = Pipe()
    let process = Process()
    process.executableURL = repository.root.appending(path: "scripts/validate-release.sh")
    process.currentDirectoryURL = repository.root
    process.arguments = [
      "--validation-mode", "development",
      "--developer-dir", developerDirectory.path,
      "--workspace", repository.root.appending(path: "DownTimed.xcworkspace").path,
      "--ci-scheme", "DownTimed-CI",
      "--ci-test-plan", "DownTimed",
      "--shipping-scheme", "DownTimed-Shipping-UI",
      "--shipping-test-plan", "DownTimedShippingUI",
      "--destination", "platform=iOS Simulator,id=FAILURE-SEMANTICS",
      "--evidence-directory", evidenceDirectory.path,
    ]
    var environment = ProcessInfo.processInfo.environment
    environment["DOWNTIMED_FAKE_XCODEBUILD_LOG"] = xcodebuildLog.path
    environment["DOWNTIMED_FAKE_XCODEBUILD_STATUS"] = String(testStatus)
    environment["DOWNTIMED_FAKE_SUMMARY_STATUS"] = String(summaryStatus)
    process.environment = environment
    process.standardOutput = standardOutput
    process.standardError = standardError

    try process.run()
    process.waitUntilExit()

    let output = String(
      decoding: standardOutput.fileHandleForReading.readDataToEndOfFile(),
      as: UTF8.self
    )
    let errorOutput = String(
      decoding: standardError.fileHandleForReading.readDataToEndOfFile(),
      as: UTF8.self
    )
    let invocationLog = try String(contentsOf: xcodebuildLog, encoding: .utf8)
    let summaryURL = evidenceDirectory.appending(path: "DownTimed-CI-summary.json")
    let summary =
      fileManager.fileExists(atPath: summaryURL.path)
      ? try Data(contentsOf: summaryURL)
      : nil
    let evidenceEntries = try Set(
      fileManager.contentsOfDirectory(atPath: evidenceDirectory.path)
    )

    return ReleaseValidationFailureResult(
      terminationStatus: process.terminationStatus,
      standardOutput: output,
      standardError: errorOutput,
      xcodebuildLog: invocationLog,
      ciSummary: summary,
      evidenceEntries: evidenceEntries
    )
  }

  private func writeExecutable(_ contents: String, to destination: URL) throws {
    try contents.write(to: destination, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes(
      [.posixPermissions: 0o755],
      ofItemAtPath: destination.path
    )
  }

  private struct RepositoryLayout {
    let root: URL

    var projectFile: URL {
      root.appending(path: "DownTimed.xcodeproj/project.pbxproj")
    }

    var privacyManifest: URL {
      root.appending(path: "DownTimed/PrivacyInfo.xcprivacy")
    }

    static func locate() throws -> Self {
      var candidate = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      let fileManager = FileManager.default

      while candidate.path != "/" {
        let projectFile = candidate.appending(path: "DownTimed.xcodeproj/project.pbxproj")
        let packageFile = candidate.appending(path: "DownTimedPackage/Package.swift")
        if fileManager.fileExists(atPath: projectFile.path),
          fileManager.fileExists(atPath: packageFile.path)
        {
          return Self(root: candidate)
        }
        candidate.deleteLastPathComponent()
      }

      throw ProjectStructureError.repositoryRootUnavailable
    }

    func testTargetName() throws -> String {
      let configuration = try String(
        contentsOf: root.appending(path: "Config/Tests.xcconfig"),
        encoding: .utf8
      )
      let entries = configuration.split(whereSeparator: \.isNewline)
      let value = entries.lazy.compactMap { line -> String? in
        let fields = line.split(separator: "=", maxSplits: 1).map {
          $0.trimmingCharacters(in: .whitespaces)
        }
        guard fields.count == 2, fields[0] == "TEST_TARGET_NAME" else { return nil }
        return fields[1]
      }.first
      guard let value else { throw ProjectStructureError.testTargetNameUnavailable }
      return value
    }

    func variableExpansionTargetID() throws -> String {
      try variableExpansionTargetID(in: "DownTimed/DownTimed.xctestplan")
    }

    func variableExpansionTargetID(in relativePath: String) throws -> String {
      let data = try Data(contentsOf: root.appending(path: relativePath))
      guard
        let document = try JSONSerialization.jsonObject(with: data) as? [String: Any],
        let options = document["defaultOptions"] as? [String: Any],
        let target = options["targetForVariableExpansion"] as? [String: Any],
        let identifier = target["identifier"] as? String
      else {
        throw ProjectStructureError.variableExpansionTargetUnavailable
      }
      return identifier
    }

    func testTargetIDs(in relativePath: String) throws -> Set<String> {
      let data = try Data(contentsOf: root.appending(path: relativePath))
      guard
        let document = try JSONSerialization.jsonObject(with: data) as? [String: Any],
        let testTargets = document["testTargets"] as? [[String: Any]]
      else {
        throw ProjectStructureError.testPlanTargetsUnavailable
      }
      let identifiers = try testTargets.map { entry in
        guard
          let target = entry["target"] as? [String: Any],
          let identifier = target["identifier"] as? String
        else {
          throw ProjectStructureError.testPlanTargetsUnavailable
        }
        return identifier
      }
      return Set(identifiers)
    }

    func xcconfigValue(_ key: String, at relativePath: String) throws -> String {
      let configuration = try String(
        contentsOf: root.appending(path: relativePath),
        encoding: .utf8
      )
      let value = configuration.split(whereSeparator: \.isNewline).lazy.compactMap {
        line -> String? in
        let fields = line.split(separator: "=", maxSplits: 1).map {
          $0.trimmingCharacters(in: .whitespaces)
        }
        guard fields.count == 2, fields[0] == key else { return nil }
        return fields[1]
      }.first
      guard let value else {
        throw ProjectStructureError.xcconfigValueUnavailable(key: key, path: relativePath)
      }
      return value
    }
  }

  private struct XcodeProject {
    struct NativeTarget {
      let id: String
      let object: [String: Any]
    }

    let objects: [String: [String: Any]]

    static func load(from file: URL) throws -> Self {
      let data = try Data(contentsOf: file)
      var format = PropertyListSerialization.PropertyListFormat.openStep
      guard
        let document = try PropertyListSerialization.propertyList(
          from: data,
          options: [],
          format: &format
        ) as? [String: Any],
        let rawObjects = document["objects"] as? [String: Any]
      else {
        throw ProjectStructureError.invalidProject
      }

      let objects = try rawObjects.reduce(into: [String: [String: Any]]()) {
        result,
        element in
        guard let object = element.value as? [String: Any] else {
          throw ProjectStructureError.invalidProjectObject(element.key)
        }
        result[element.key] = object
      }
      return Self(objects: objects)
    }

    func nativeTarget(named name: String) throws -> NativeTarget {
      let matches = objects.compactMap { id, object -> NativeTarget? in
        guard object["isa"] as? String == "PBXNativeTarget",
          object["name"] as? String == name
        else { return nil }
        return NativeTarget(id: id, object: object)
      }
      guard matches.count == 1, let match = matches.first else {
        throw ProjectStructureError.nativeTargetCount(name: name, count: matches.count)
      }
      return match
    }

    func packageProductNames(for target: NativeTarget) throws -> Set<String> {
      let identifiers = target.object["packageProductDependencies"] as? [String] ?? []
      return try Set(identifiers.map(productName(for:)))
    }

    func frameworkProductNames(for target: NativeTarget) throws -> Set<String> {
      let phaseIDs = target.object["buildPhases"] as? [String] ?? []
      let frameworkPhases = try phaseIDs.compactMap { identifier -> [String: Any]? in
        let phase = try object(identifier)
        return phase["isa"] as? String == "PBXFrameworksBuildPhase" ? phase : nil
      }
      guard frameworkPhases.count == 1, let frameworkPhase = frameworkPhases.first else {
        throw ProjectStructureError.frameworkPhaseCount(
          target: target.id,
          count: frameworkPhases.count
        )
      }

      let buildFileIDs = frameworkPhase["files"] as? [String] ?? []
      let names = try buildFileIDs.compactMap { identifier -> String? in
        let buildFile = try object(identifier)
        guard let productReference = buildFile["productRef"] as? String else { return nil }
        return try productName(for: productReference)
      }
      return Set(names)
    }

    func dependentTargetIDs(for target: NativeTarget) throws -> Set<String> {
      let dependencyIDs = target.object["dependencies"] as? [String] ?? []
      return try Set(
        dependencyIDs.map { identifier in
          let dependency = try object(identifier)
          guard let targetID = dependency["target"] as? String else {
            throw ProjectStructureError.targetDependencyUnavailable(identifier)
          }
          return targetID
        })
    }

    func testTargetID(for target: NativeTarget) throws -> String {
      let projectObjects = objects.values.filter { $0["isa"] as? String == "PBXProject" }
      guard
        projectObjects.count == 1,
        let project = projectObjects.first,
        let attributes = project["attributes"] as? [String: Any],
        let targetAttributes = attributes["TargetAttributes"] as? [String: Any],
        let testedAttributes = targetAttributes[target.id] as? [String: Any],
        let testTargetID = testedAttributes["TestTargetID"] as? String
      else {
        throw ProjectStructureError.testTargetIDUnavailable(target.id)
      }
      return testTargetID
    }

    func buildSettingValues(_ key: String, for target: NativeTarget) throws -> Set<String> {
      guard let configurationListID = target.object["buildConfigurationList"] as? String else {
        throw ProjectStructureError.configurationListUnavailable(target.id)
      }
      let configurationList = try object(configurationListID)
      let configurationIDs = configurationList["buildConfigurations"] as? [String] ?? []
      return try Set(
        configurationIDs.compactMap { identifier -> String? in
          let configuration = try object(identifier)
          let settings = configuration["buildSettings"] as? [String: Any]
          return settings?[key] as? String
        })
    }

    func membershipExceptions(
      forSynchronizedRootPath path: String,
      target: NativeTarget
    ) throws -> Set<String> {
      let roots = objects.values.filter {
        $0["isa"] as? String == "PBXFileSystemSynchronizedRootGroup"
          && $0["path"] as? String == path
      }
      guard roots.count == 1, let root = roots.first else {
        throw ProjectStructureError.synchronizedRootCount(path: path, count: roots.count)
      }
      let exceptionIDs = root["exceptions"] as? [String] ?? []
      let matchingSets = try exceptionIDs.compactMap { identifier -> [String: Any]? in
        let exceptionSet = try object(identifier)
        return exceptionSet["target"] as? String == target.id ? exceptionSet : nil
      }
      guard matchingSets.count == 1, let matchingSet = matchingSets.first else {
        throw ProjectStructureError.membershipExceptionSetCount(
          target: target.id,
          count: matchingSets.count
        )
      }
      return Set(matchingSet["membershipExceptions"] as? [String] ?? [])
    }

    func configurationNames(for target: NativeTarget) throws -> Set<String> {
      guard let configurationListID = target.object["buildConfigurationList"] as? String else {
        throw ProjectStructureError.configurationListUnavailable(target.id)
      }
      let configurationList = try object(configurationListID)
      let configurationIDs = configurationList["buildConfigurations"] as? [String] ?? []
      return try Set(
        configurationIDs.map { identifier in
          let configuration = try object(identifier)
          guard let name = configuration["name"] as? String else {
            throw ProjectStructureError.configurationNameUnavailable(identifier)
          }
          return name
        })
    }

    private func object(_ identifier: String) throws -> [String: Any] {
      guard let object = objects[identifier] else {
        throw ProjectStructureError.projectObjectUnavailable(identifier)
      }
      return object
    }

    private func productName(for identifier: String) throws -> String {
      let product = try object(identifier)
      guard let name = product["productName"] as? String else {
        throw ProjectStructureError.productNameUnavailable(identifier)
      }
      return name
    }

  }

  private enum ProjectStructureError: Error {
    case repositoryRootUnavailable
    case invalidProject
    case invalidProjectObject(String)
    case nativeTargetCount(name: String, count: Int)
    case projectObjectUnavailable(String)
    case productNameUnavailable(String)
    case frameworkPhaseCount(target: String, count: Int)
    case targetDependencyUnavailable(String)
    case testTargetIDUnavailable(String)
    case configurationListUnavailable(String)
    case synchronizedRootCount(path: String, count: Int)
    case membershipExceptionSetCount(target: String, count: Int)
    case testTargetNameUnavailable
    case variableExpansionTargetUnavailable
    case testPlanTargetsUnavailable
    case xcconfigValueUnavailable(key: String, path: String)
    case configurationNameUnavailable(String)
  }
#endif
