import Foundation
import Testing

@testable import DownTimedReleaseValidation

@Suite("Checked-in release traceability")
struct CheckedInTraceabilityManifestTests {
  @Test
  func currentManifestIsTruthfulInDevelopmentAndFailClosedForRelease() throws {
    let repositoryRoot = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
    let manifestURL = repositoryRoot.appending(
      path: "Documentation/Release/V1TestTraceability.json"
    )
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let manifest = try decoder.decode(
      TraceabilityManifest.self,
      from: Data(contentsOf: manifestURL)
    )

    #expect(manifest.schemaVersion == 1)
    #expect(manifest.releaseScope.completeness == .incompletePendingDecisions)
    #expect(manifest.releaseScope.coverageReview == nil)
    #expect(manifest.artifacts.isEmpty)
    #expect(
      Set(manifest.cases.map(\.caseKey))
        == Set([
          "TEST-TRACK-001/C001",
          "TEST-TRACK-002/C001",
          "TEST-TRACK-015/C001",
          "TEST-TRACK-017/C001",
          "TEST-TRACK-017/C002",
          "TEST-AX-001/C001",
          "TEST-AX-001/C002",
        ]))
    #expect(manifest.cases.allSatisfy { $0.result.status == .notRun })

    let validator = TraceabilityValidator()
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let development = validator.validate(
      manifest,
      repositoryRoot: repositoryRoot,
      mode: .development,
      now: now
    )
    #expect(!development.hasErrors)
    #expect(development.diagnostics.first?.code == "scope.incomplete")
    #expect(development.diagnostics.filter { $0.code == "case.not-run" }.count == 7)

    let release = validator.validate(
      manifest,
      repositoryRoot: repositoryRoot,
      mode: .release,
      now: now,
      sourceRevision: "unverified-test-revision"
    )
    #expect(release.hasErrors)
    #expect(release.diagnostics.first?.code == "scope.incomplete")
  }
}
