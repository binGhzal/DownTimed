import CryptoKit
import Foundation
import Testing

@testable import DownTimedReleaseValidation

@Suite("Release traceability validator")
struct TraceabilityValidatorTests {
  @Test
  func developmentModeAcceptsTruthfulPartialScopeAndReportsCoverageGaps() throws {
    let repository = try TestRepository.make()
    let manifest = repository.validManifest()

    let report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .development,
      now: repository.now
    )

    #expect(!report.hasErrors)
    #expect(report.diagnostics.map(\.code).contains("scope.incomplete"))
    #expect(report.diagnostics.map(\.code).contains("case.not-run"))
  }

  @Test
  func releaseModeFailsIncompleteScopeBeforeCaseResults() throws {
    let repository = try TestRepository.make()

    let report = TraceabilityValidator().validate(
      repository.validManifest(),
      repositoryRoot: repository.root,
      mode: .release,
      now: repository.now
    )

    #expect(report.hasErrors)
    #expect(report.diagnostics.first?.code == "scope.incomplete")
    #expect(report.diagnostics.map(\.code).contains("case.not-run"))
  }

  @Test
  func duplicateAndRetiredCaseKeysCannotBeReused() throws {
    let repository = try TestRepository.make()
    let original = repository.validManifest().cases[0]
    var manifest = repository.validManifest()
    manifest.cases.append(original)
    manifest.retiredCaseKeys = [original.caseKey]

    let report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .development,
      now: repository.now
    )

    #expect(report.diagnostics.map(\.code).contains("case-key.duplicate"))
    #expect(report.diagnostics.map(\.code).contains("case-key.retired-reuse"))
  }

  @Test
  func unknownParentAndTraceabilityIdentifiersFailValidation() throws {
    let repository = try TestRepository.make()
    var manifest = repository.validManifest()
    manifest.cases[0].stableID = "TEST-TRACK-999"
    manifest.cases[0].caseKey = "TEST-TRACK-999/C001"
    manifest.cases[0].traceability.requirements = ["DT-TRACK-999"]

    let report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .development,
      now: repository.now
    )

    #expect(report.diagnostics.map(\.code).contains("stable-id.unknown"))
    #expect(report.diagnostics.map(\.code).contains("traceability.unknown"))
  }

  @Test
  func passRequiresCurrentArtifactAndExactSourceSymbol() throws {
    let repository = try TestRepository.make()
    var manifest = repository.validManifest()
    manifest.cases[0].result = .init(status: .pass, artifactID: nil)
    manifest.cases[0].implementation.symbol = "missingSymbol"

    let report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .development,
      now: repository.now
    )

    #expect(report.diagnostics.map(\.code).contains("result.artifact-required"))
    #expect(report.diagnostics.map(\.code).contains("implementation.symbol-count"))
  }

  @Test
  func parameterizedSiblingsRequireDistinctParameterKeysAndArtifacts() throws {
    let repository = try TestRepository.make()
    var manifest = repository.validManifest()
    var second = manifest.cases[0]
    second.caseKey = "TEST-TRACK-001/C002"
    second.implementation.parameterKey = "active"
    manifest.cases[0].implementation.parameterKey = "active"
    manifest.cases[0].result = .init(status: .pass, artifactID: "ART-001")
    second.result = .init(status: .pass, artifactID: "ART-001")
    manifest.cases.append(second)
    manifest.artifacts = [try repository.artifact(id: "ART-001")]

    let report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .development,
      now: repository.now
    )

    #expect(report.diagnostics.map(\.code).contains("parameter-key.duplicate"))
    #expect(report.diagnostics.map(\.code).contains("parameter-artifact.collapsed"))
  }

  @Test
  func quarantineAndNotIncludedResultsRequireTheirPolicyEvidence() throws {
    let repository = try TestRepository.make()
    var manifest = repository.validManifest()
    manifest.cases[0].result = .init(
      status: .quarantined,
      artifactID: "ART-001",
      owner: nil,
      expiresAt: repository.now.addingTimeInterval(8 * 86_400),
      replacementCaseKey: nil
    )
    manifest.artifacts = [try repository.artifact(id: "ART-001")]

    var excluded = manifest.cases[0]
    excluded.caseKey = "TEST-TRACK-001/C002"
    excluded.result = .init(status: .notIncluded)
    manifest.cases.append(excluded)

    let report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .development,
      now: repository.now
    )

    let codes = report.diagnostics.map(\.code)
    #expect(codes.contains("quarantine.owner-required"))
    #expect(codes.contains("quarantine.expiry-invalid"))
    #expect(codes.contains("quarantine.replacement-required"))
    #expect(codes.contains("not-included.decision-required"))
  }

  @Test
  func completeReleaseScopeWithPassingCurrentEvidenceIsValid() throws {
    let repository = try TestRepository.make()
    var manifest = repository.validManifest()
    manifest.releaseScope.completeness = .completeApprovedSlice
    manifest.releaseScope.unresolvedDecisionIDs = []
    manifest.cases[0].result = .init(status: .pass, artifactID: "ART-001")
    manifest.artifacts = [try repository.artifact(id: "ART-001")]
    try repository.attachCoverageReview(to: &manifest)

    let report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .release,
      now: repository.now,
      sourceRevision: "CURRENT-REVISION"
    )

    #expect(!report.hasErrors)
    #expect(report.diagnostics.isEmpty)
  }

  @Test
  func completeScopeAccountsForExcludedParentsWithoutFakeExecutableCases() throws {
    let repository = try TestRepository.make()
    try repository.appendTestParent("TEST-TRACK-002")
    var manifest = repository.validManifest()
    manifest.releaseScope.completeness = .completeApprovedSlice
    manifest.releaseScope.unresolvedDecisionIDs = []
    manifest.releaseScope.excludedTests = [
      .init(stableID: "TEST-TRACK-002", approvedDecisionID: "DEC-SCOPE-001")
    ]
    manifest.cases[0].result = .init(status: .pass, artifactID: "ART-001")
    manifest.artifacts = [try repository.artifact(id: "ART-001")]
    try repository.attachCoverageReview(to: &manifest)

    let report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .release,
      now: repository.now,
      sourceRevision: "CURRENT-REVISION"
    )

    #expect(!report.hasErrors)
    #expect(report.diagnostics.isEmpty)
  }

  @Test
  func completeScopeFailsWhenAParentIsNeitherRequiredNorDecisionExcluded() throws {
    let repository = try TestRepository.make()
    try repository.appendTestParent("TEST-TRACK-002")
    var manifest = repository.validManifest()
    manifest.releaseScope.completeness = .completeApprovedSlice
    manifest.releaseScope.unresolvedDecisionIDs = []
    manifest.cases[0].result = .init(status: .pass, artifactID: "ART-001")
    manifest.artifacts = [try repository.artifact(id: "ART-001")]
    try repository.attachCoverageReview(to: &manifest)

    let report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .release,
      now: repository.now,
      sourceRevision: "CURRENT-REVISION"
    )

    #expect(report.diagnostics.map(\.code).contains("scope.parent-unaccounted"))
  }

  @Test
  func requiredParentMayContainAnApprovedNotIncludedChild() throws {
    let repository = try TestRepository.make()
    try repository.appendImplementation(symbol: "excludedBranch")
    var manifest = repository.validManifest()
    manifest.releaseScope.completeness = .completeApprovedSlice
    manifest.releaseScope.unresolvedDecisionIDs = []
    manifest.cases[0].result = .init(status: .pass, artifactID: "ART-001")
    var excluded = manifest.cases[0]
    excluded.caseKey = "TEST-TRACK-001/C002"
    excluded.implementation.symbol = "excludedBranch"
    excluded.result = .init(
      status: .notIncluded,
      approvedDecisionID: "DEC-SCOPE-001"
    )
    manifest.cases.append(excluded)
    manifest.artifacts = [try repository.artifact(id: "ART-001")]
    try repository.attachCoverageReview(to: &manifest)

    let report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .release,
      now: repository.now,
      sourceRevision: "CURRENT-REVISION"
    )

    #expect(!report.hasErrors)
  }

  @Test
  func validInfrastructureQuarantineUsesAPassingSameParentReplacement() throws {
    let repository = try TestRepository.make()
    try repository.appendImplementation(symbol: "replacementCoverage")
    var manifest = repository.validManifest()
    manifest.releaseScope.completeness = .completeApprovedSlice
    manifest.releaseScope.unresolvedDecisionIDs = []
    manifest.cases[0].result = .init(
      status: .quarantined,
      artifactID: "ART-001",
      owner: "release engineering",
      expiresAt: repository.now.addingTimeInterval(86_400),
      replacementCaseKey: "TEST-TRACK-001/C002",
      infrastructureFlakeEvidence: "Swift Testing runner defect reproduced independently"
    )
    var replacement = manifest.cases[0]
    replacement.caseKey = "TEST-TRACK-001/C002"
    replacement.implementation.symbol = "replacementCoverage"
    replacement.result = .init(status: .pass, artifactID: "ART-002")
    manifest.cases.append(replacement)
    manifest.artifacts = [
      try repository.artifact(id: "ART-001"),
      try repository.artifact(id: "ART-002"),
    ]
    try repository.attachCoverageReview(to: &manifest)

    let report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .release,
      now: repository.now,
      sourceRevision: "CURRENT-REVISION"
    )

    #expect(!report.hasErrors)
    #expect(report.diagnostics.map(\.code) == ["case.quarantined"])
  }

  @Test
  func duplicateArtifactsReportDiagnosticsWithoutTrapping() throws {
    let repository = try TestRepository.make()
    var manifest = repository.validManifest()
    let artifact = try repository.artifact(id: "ART-001")
    manifest.artifacts = [artifact, artifact]

    let report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .development,
      now: repository.now
    )

    #expect(report.diagnostics.map(\.code).contains("artifact.duplicate"))
  }

  @Test
  func artifactLocatorAndDigestAreVerifiedAgainstRepositoryBytes() throws {
    let repository = try TestRepository.make()
    var manifest = repository.validManifest()
    manifest.cases[0].result = .init(status: .pass, artifactID: "ART-001")
    var artifact = try repository.artifact(id: "ART-001")
    artifact.sha256 = String(repeating: "0", count: 64)
    manifest.artifacts = [artifact]

    var report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .development,
      now: repository.now
    )
    #expect(report.diagnostics.map(\.code).contains("artifact.sha256.mismatch"))

    artifact.locator = "../outside.log"
    manifest.artifacts = [artifact]
    report = TraceabilityValidator().validate(
      manifest,
      repositoryRoot: repository.root,
      mode: .development,
      now: repository.now
    )
    #expect(report.diagnostics.map(\.code).contains("artifact.locator.unsafe"))
  }
}

private struct TestRepository {
  let root: URL
  let now = Date(timeIntervalSince1970: 1_800_000_000)

  static func make() throws -> Self {
    let root = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedTraceabilityTests-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let product = root.appending(path: "Documentation/Product", directoryHint: .isDirectory)
    let source = root.appending(
      path: "DownTimedPackage/Tests/DownTimedApplicationTests",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(at: product, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
    try "`DEC-SCOPE-001` `DEC-CLOUD-V1-SCOPE-001`".write(
      to: product.appending(path: "00-scope-and-decisions.md"),
      atomically: true,
      encoding: .utf8
    )
    try "| **TEST-TRACK-001** | Just Enjoying starts. |\n| **RISK-EVENT-001** | Event risk. |"
      .write(
        to: product.appending(path: "08-test-and-release-strategy.md"),
        atomically: true,
        encoding: .utf8
      )
    try "`DT-TRACK-002` `FLOW-DT-TRACK-001`".write(
      to: product.appending(path: "03-downtimed-information-architecture.md"),
      atomically: true,
      encoding: .utf8
    )
    try "`DATA-TRACK-SESSION-001`".write(
      to: product.appending(path: "04-downtimed-domain-and-sync.md"),
      atomically: true,
      encoding: .utf8
    )
    try "`AX-PROGRESS-001`".write(
      to: product.appending(path: "07-accessibility-and-platform-matrix.md"),
      atomically: true,
      encoding: .utf8
    )
    try "`FLOW-DT-TRACK-001`".write(
      to: product.appending(path: "09-downtimed-flow-atlas.md"),
      atomically: true,
      encoding: .utf8
    )
    try "@Test func startsJustEnjoying() {}".write(
      to: source.appending(path: "StartTrackingTests.swift"),
      atomically: true,
      encoding: .utf8
    )
    return Self(root: root)
  }

  func validManifest() -> TraceabilityManifest {
    TraceabilityManifest(
      schemaVersion: 1,
      suiteRevision: "foundation-r2",
      releaseScope: .init(
        decisionID: "DEC-SCOPE-001",
        branch: "tracker-first-vertical-slice",
        completeness: .incompletePendingDecisions,
        unresolvedDecisionIDs: ["DEC-CLOUD-V1-SCOPE-001"],
        requiredTestIDs: ["TEST-TRACK-001"]
      ),
      cases: [
        .init(
          stableID: "TEST-TRACK-001",
          caseKey: "TEST-TRACK-001/C001",
          traceability: .init(
            requirements: ["DT-TRACK-002"],
            flows: ["FLOW-DT-TRACK-001"],
            dataOwners: ["DATA-TRACK-SESSION-001"],
            accessibility: ["AX-PROGRESS-001"],
            risks: ["RISK-EVENT-001"]
          ),
          preconditions: .init(
            storeVersion: "not-applicable: in-memory application contract",
            accountState: "device-local",
            network: "offline; no adapter",
            permissions: "none",
            locale: "not-applicable: no localized input",
            clock: "fixed fixture clock",
            fixtureVersion: "inline-fixture-v1",
            deviceClass: "unit host"
          ),
          action: .init(kind: .semanticCommand, steps: ["Start Just Enjoying"]),
          oracle: .init(
            projections: ["One active Just Enjoying session has no numeric progress"],
            forbiddenEffectsAbsent: ["No fabricated numeric progress"]
          ),
          failureEvidence: .init(
            kind: .expectedRedAssertion,
            detail: "#expect(session.state == .active)"
          ),
          platform: .unitHost,
          implementation: .init(
            testTarget: "DownTimedApplicationTests",
            sourceFile:
              "DownTimedPackage/Tests/DownTimedApplicationTests/StartTrackingTests.swift",
            symbol: "startsJustEnjoying"
          ),
          result: .init(status: .notRun)
        )
      ],
      retiredCaseKeys: [],
      artifacts: []
    )
  }

  func appendTestParent(_ stableID: String) throws {
    let url = root.appending(path: "Documentation/Product/08-test-and-release-strategy.md")
    let handle = try FileHandle(forWritingTo: url)
    try handle.seekToEnd()
    try handle.write(contentsOf: Data("\n| **\(stableID)** | Additional parent. |".utf8))
    try handle.close()
  }

  func appendImplementation(symbol: String) throws {
    let url = root.appending(
      path: "DownTimedPackage/Tests/DownTimedApplicationTests/StartTrackingTests.swift"
    )
    let handle = try FileHandle(forWritingTo: url)
    try handle.seekToEnd()
    try handle.write(contentsOf: Data("\n@Test func \(symbol)() {}".utf8))
    try handle.close()
  }

  func attachCoverageReview(to manifest: inout TraceabilityManifest) throws {
    let specification = try Data(
      contentsOf: root.appending(
        path: "Documentation/Product/08-test-and-release-strategy.md"
      )
    )
    manifest.releaseScope.coverageReview = .init(
      specificationSHA256: TraceabilityCoverageFingerprint.specification(specification),
      scopeSHA256: TraceabilityCoverageFingerprint.scope(manifest),
      reviewer: "test release reviewer",
      reviewedAt: now.addingTimeInterval(-60),
      decisionReferenceID: manifest.releaseScope.decisionID
    )
  }

  func artifact(id: String) throws -> TraceabilityArtifact {
    let artifacts = root.appending(
      path: "Documentation/Release/Artifacts",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(at: artifacts, withIntermediateDirectories: true)
    let bytes = Data("verified artifact \(id)\n".utf8)
    let locator = "Documentation/Release/Artifacts/\(id).log"
    try bytes.write(to: root.appending(path: locator))
    let digest = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
    return TraceabilityArtifact(
      id: id,
      kind: .redactedLog,
      locator: locator,
      sha256: digest,
      sourceRevision: "CURRENT-REVISION",
      generatedAt: now.addingTimeInterval(-60),
      platform: .unitHost,
      toolchain: "Swift 6.2",
      command: "swift test"
    )
  }
}
