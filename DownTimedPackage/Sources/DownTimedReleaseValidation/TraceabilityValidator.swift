import CryptoKit
import Foundation

public struct TraceabilityValidator: Sendable {
  public init() {}

  public func validate(
    _ manifest: TraceabilityManifest,
    repositoryRoot: URL,
    mode: TraceabilityValidationMode,
    now: Date,
    sourceRevision: String? = nil
  ) -> TraceabilityValidationReport {
    var state = ValidationState(
      manifest: manifest,
      repositoryRoot: repositoryRoot.standardizedFileURL,
      mode: mode,
      now: now,
      sourceRevision: sourceRevision
    )
    state.validate()
    return TraceabilityValidationReport(diagnostics: state.diagnostics)
  }
}

private struct ValidationState {
  let manifest: TraceabilityManifest
  let repositoryRoot: URL
  let mode: TraceabilityValidationMode
  let now: Date
  let sourceRevision: String?
  var diagnostics: [TraceabilityDiagnostic] = []

  private var specification: SpecificationIndex?

  init(
    manifest: TraceabilityManifest,
    repositoryRoot: URL,
    mode: TraceabilityValidationMode,
    now: Date,
    sourceRevision: String?
  ) {
    self.manifest = manifest
    self.repositoryRoot = repositoryRoot
    self.mode = mode
    self.now = now
    self.sourceRevision = sourceRevision
    self.specification = try? SpecificationIndex.load(from: repositoryRoot)
  }

  mutating func validate() {
    validateScopeFirst()
    validateManifestHeader()
    guard let specification else {
      error(
        "specification.unavailable",
        "Canonical Product 00, 03, 04, 07, 08, or 09 specification could not be read."
      )
      return
    }
    validateScopeReferences(in: specification)
    validateCaseKeys()
    validateArtifacts()
    validateCases(in: specification)
    validateParameterizedCases()
    validateCompleteParentPartition(in: specification)
    validateCoverageReview(in: specification)
  }

  private mutating func validateScopeFirst() {
    switch manifest.releaseScope.completeness {
    case .incompletePendingDecisions:
      add(
        mode == .release ? .error : .warning,
        "scope.incomplete",
        "Release scope is incomplete; unresolved decisions: "
          + manifest.releaseScope.unresolvedDecisionIDs.joined(separator: ", ") + "."
      )
    case .completeApprovedSlice:
      if !manifest.releaseScope.unresolvedDecisionIDs.isEmpty {
        error(
          "scope.complete-with-unresolved-decisions",
          "A complete approved slice cannot retain unresolved decisions."
        )
      }
    }
  }

  private mutating func validateManifestHeader() {
    if manifest.schemaVersion != 1 {
      error("schema-version.unsupported", "schemaVersion must equal 1.")
    }
    requireNonempty(manifest.suiteRevision, code: "suite-revision.blank")
    requireNonempty(manifest.releaseScope.decisionID, code: "scope.decision.blank")
    requireNonempty(manifest.releaseScope.branch, code: "scope.branch.blank")
    if manifest.releaseScope.completeness == .incompletePendingDecisions,
      manifest.releaseScope.unresolvedDecisionIDs.isEmpty
    {
      error(
        "scope.incomplete-without-decision",
        "Incomplete scope must name at least one unresolved decision."
      )
    }
  }

  private mutating func validateScopeReferences(in specification: SpecificationIndex) {
    validateDecisionID(manifest.releaseScope.decisionID, in: specification)
    for decisionID in manifest.releaseScope.unresolvedDecisionIDs {
      validateDecisionID(decisionID, in: specification)
    }
    reportDuplicates(
      manifest.releaseScope.requiredTestIDs,
      code: "scope.required-test.duplicate",
      label: "required TEST ID"
    )
    for stableID in manifest.releaseScope.requiredTestIDs
    where !specification.tests.contains(stableID) {
      error("scope.required-test.unknown", "Unknown required TEST ID \(stableID).")
    }
    reportDuplicates(
      manifest.releaseScope.excludedTests.map(\.stableID),
      code: "scope.excluded-test.duplicate",
      label: "excluded TEST ID"
    )
    let required = Set(manifest.releaseScope.requiredTestIDs)
    for exclusion in manifest.releaseScope.excludedTests {
      if !specification.tests.contains(exclusion.stableID) {
        error("scope.excluded-test.unknown", "Unknown excluded TEST ID \(exclusion.stableID).")
      }
      if required.contains(exclusion.stableID) {
        error(
          "scope.test-required-and-excluded",
          "TEST ID \(exclusion.stableID) is both required and excluded."
        )
      }
      validateDecisionID(exclusion.approvedDecisionID, in: specification)
    }
  }

  private mutating func validateCaseKeys() {
    let keys = manifest.cases.map(\.caseKey)
    reportDuplicates(keys, code: "case-key.duplicate", label: "case key")
    reportDuplicates(
      manifest.retiredCaseKeys,
      code: "case-key.retired-duplicate",
      label: "retired case key"
    )
    let retired = Set(manifest.retiredCaseKeys)
    for key in keys where retired.contains(key) {
      error("case-key.retired-reuse", "Retired case key \(key) is reused.")
    }
    for key in manifest.retiredCaseKeys where !Self.isCaseKey(key) {
      error("case-key.retired-malformed", "Retired case key \(key) is malformed.")
    }
  }

  private mutating func validateArtifacts() {
    reportDuplicates(manifest.artifacts.map(\.id), code: "artifact.duplicate", label: "artifact ID")
    for artifact in manifest.artifacts {
      validateArtifact(artifact)
    }
  }

  private mutating func validateArtifact(_ artifact: TraceabilityArtifact) {
    requireNonempty(artifact.id, code: "artifact.id.blank")
    requireNonempty(artifact.sourceRevision, code: "artifact.source-revision.blank")
    requireNonempty(artifact.toolchain, code: "artifact.toolchain.blank")
    requireNonempty(artifact.command, code: "artifact.command.blank")
    if artifact.generatedAt > now {
      error("artifact.timestamp.future", "Artifact \(artifact.id) has a future generatedAt.")
    }
    guard Self.isSHA256(artifact.sha256) else {
      error("artifact.sha256.malformed", "Artifact \(artifact.id) SHA-256 is malformed.")
      return
    }
    guard let artifactURL = safeRepositoryURL(for: artifact.locator) else {
      error(
        "artifact.locator.unsafe",
        "Artifact \(artifact.id) locator must be a nonescaping repository-relative path."
      )
      return
    }
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: artifactURL.path, isDirectory: &isDirectory)
    else {
      error("artifact.locator.missing", "Artifact \(artifact.id) locator does not exist.")
      return
    }
    guard !isDirectory.boolValue else {
      error(
        "artifact.directory-unarchived",
        "Artifact \(artifact.id) is a directory; archive it as one immutable regular file before hashing."
      )
      return
    }
    guard !Self.isSymbolicLink(artifactURL) else {
      error("artifact.locator.symlink", "Artifact \(artifact.id) locator cannot be a symlink.")
      return
    }
    do {
      let data = try Data(contentsOf: artifactURL, options: [.mappedIfSafe])
      let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
      if digest != artifact.sha256.lowercased() {
        error("artifact.sha256.mismatch", "Artifact \(artifact.id) bytes do not match SHA-256.")
      }
    } catch {
      self.error("artifact.unreadable", "Artifact \(artifact.id) could not be read: \(error).")
    }
  }

  private mutating func validateCases(in specification: SpecificationIndex) {
    let artifacts = manifest.artifacts.reduce(into: [String: TraceabilityArtifact]()) {
      result, artifact in
      if result[artifact.id] == nil { result[artifact.id] = artifact }
    }
    let cases = manifest.cases.reduce(into: [String: TraceabilityCase]()) { result, testCase in
      if result[testCase.caseKey] == nil { result[testCase.caseKey] = testCase }
    }
    for (index, testCase) in manifest.cases.enumerated() {
      validateCase(testCase, index: index, in: specification, artifacts: artifacts, cases: cases)
    }
  }

  private mutating func validateCase(
    _ testCase: TraceabilityCase,
    index: Int,
    in specification: SpecificationIndex,
    artifacts: [String: TraceabilityArtifact],
    cases: [String: TraceabilityCase]
  ) {
    let label = "cases[\(index)] \(testCase.caseKey)"
    if !specification.tests.contains(testCase.stableID) {
      error("stable-id.unknown", "\(label) has unknown parent \(testCase.stableID).")
    }
    if !Self.isCaseKey(testCase.caseKey) {
      error("case-key.malformed", "\(label) has malformed case key.")
    } else if !testCase.caseKey.hasPrefix(testCase.stableID + "/") {
      error("case-key.parent-mismatch", "\(label) does not match its parent TEST ID.")
    }
    validateTraceability(testCase.traceability, label: label, in: specification)
    validatePreconditions(testCase.preconditions, label: label)
    validateStatements(testCase.action.steps, code: "action.blank", label: label)
    validateOracle(testCase.oracle, label: label)
    requireNonempty(testCase.failureEvidence.detail, code: "failure-evidence.blank", label: label)
    validateImplementation(testCase.implementation, label: label)
    validateResult(
      testCase,
      label: label,
      in: specification,
      artifacts: artifacts,
      cases: cases
    )
  }

  private mutating func validateTraceability(
    _ links: TraceabilityLinks,
    label: String,
    in specification: SpecificationIndex
  ) {
    let requiredGroups: [(String, [String], Set<String>)] = [
      ("DT requirement", links.requirements, specification.requirements),
      ("FLOW journey", links.flows, specification.flows),
      ("DATA owner", links.dataOwners, specification.dataOwners),
      ("RISK", links.risks, specification.risks),
    ]
    for (name, identifiers, known) in requiredGroups {
      if identifiers.isEmpty {
        error("traceability.missing", "\(label) has no mapped \(name).")
      }
      reportDuplicates(
        identifiers,
        code: "traceability.duplicate",
        label: "\(label) \(name)"
      )
      for identifier in identifiers where !known.contains(identifier) {
        error("traceability.unknown", "\(label) maps unknown identifier \(identifier).")
      }
    }
    reportDuplicates(
      links.accessibility,
      code: "traceability.duplicate",
      label: "\(label) AX requirement"
    )
    for identifier in links.accessibility where !specification.accessibility.contains(identifier) {
      error("traceability.unknown", "\(label) maps unknown identifier \(identifier).")
    }
  }

  private mutating func validatePreconditions(
    _ preconditions: TraceabilityPreconditions,
    label: String
  ) {
    let fields = [
      ("storeVersion", preconditions.storeVersion),
      ("accountState", preconditions.accountState),
      ("network", preconditions.network),
      ("permissions", preconditions.permissions),
      ("locale", preconditions.locale),
      ("clock", preconditions.clock),
      ("fixtureVersion", preconditions.fixtureVersion),
      ("deviceClass", preconditions.deviceClass),
    ]
    for (name, value) in fields where Self.isBlank(value) {
      error("precondition.blank", "\(label) precondition \(name) is blank.")
    }
  }

  private mutating func validateOracle(_ oracle: TraceabilityOracle, label: String) {
    validateStatements(oracle.allStatements, code: "oracle.blank", label: label)
    if oracle.allStatements.isEmpty {
      error("oracle.missing", "\(label) has no oracle.")
    }
    if oracle.forbiddenEffectsAbsent.isEmpty {
      error(
        "oracle.forbidden-effects-missing",
        "\(label) must state at least one forbidden effect that remains absent."
      )
    }
  }

  private mutating func validateImplementation(
    _ implementation: TraceabilityImplementation,
    label: String
  ) {
    requireNonempty(implementation.testTarget, code: "implementation.target.blank", label: label)
    requireNonempty(implementation.symbol, code: "implementation.symbol.blank", label: label)
    guard let sourceURL = safeRepositoryURL(for: implementation.sourceFile) else {
      error("implementation.source.unsafe", "\(label) sourceFile is not repository-relative.")
      return
    }
    guard !Self.isSymbolicLink(sourceURL) else {
      error("implementation.source.symlink", "\(label) sourceFile cannot be a symlink.")
      return
    }
    guard let source = try? String(contentsOf: sourceURL, encoding: .utf8) else {
      error("implementation.source.missing", "\(label) sourceFile cannot be read.")
      return
    }
    let escaped = NSRegularExpression.escapedPattern(for: implementation.symbol)
    let pattern = #"\bfunc\s+"# + escaped + #"\s*\("#
    let count = Self.matchCount(pattern: pattern, in: source)
    if count != 1 {
      error(
        "implementation.symbol-count",
        "\(label) implementation symbol occurs \(count) times; expected exactly one."
      )
    }
  }

  private mutating func validateResult(
    _ testCase: TraceabilityCase,
    label: String,
    in specification: SpecificationIndex,
    artifacts: [String: TraceabilityArtifact],
    cases: [String: TraceabilityCase]
  ) {
    let result = testCase.result
    switch result.status {
    case .notRun:
      rejectArtifact(result, label: label)
      add(
        mode == .release ? .error : .warning,
        "case.not-run",
        "\(label) has not run."
      )
    case .pass:
      validateRequiredArtifact(for: testCase, label: label, artifacts: artifacts)
    case .fail:
      validateRequiredArtifact(for: testCase, label: label, artifacts: artifacts)
      add(
        mode == .release ? .error : .warning,
        "case.failed",
        "\(label) failed."
      )
    case .quarantined:
      validateRequiredArtifact(for: testCase, label: label, artifacts: artifacts)
      validateQuarantine(testCase, label: label, cases: cases)
      warning(
        "case.quarantined",
        "\(label) is quarantined behind a nonquarantined passing replacement."
      )
    case .notIncluded:
      rejectArtifact(result, label: label)
      guard let decisionID = result.approvedDecisionID, !Self.isBlank(decisionID) else {
        error("not-included.decision-required", "\(label) lacks an approved decision ID.")
        return
      }
      validateDecisionID(decisionID, in: specification)
    }
  }

  private mutating func validateRequiredArtifact(
    for testCase: TraceabilityCase,
    label: String,
    artifacts: [String: TraceabilityArtifact]
  ) {
    guard let artifactID = testCase.result.artifactID, !Self.isBlank(artifactID) else {
      error("result.artifact-required", "\(label) requires an artifact ID.")
      return
    }
    guard let artifact = artifacts[artifactID] else {
      error("result.artifact-unknown", "\(label) references unknown artifact \(artifactID).")
      return
    }
    if artifact.platform != testCase.platform {
      error("artifact.platform-mismatch", "\(label) and artifact \(artifactID) platforms differ.")
    }
    if mode == .release {
      guard let sourceRevision, !Self.isBlank(sourceRevision) else {
        error(
          "artifact.current-revision-unavailable",
          "Release validation requires an exact source-tree fingerprint."
        )
        return
      }
      if artifact.sourceRevision != sourceRevision {
        error(
          "artifact.source-revision-mismatch",
          "Artifact \(artifactID) is not bound to current source provenance."
        )
      }
    }
  }

  private mutating func rejectArtifact(_ result: TraceabilityResult, label: String) {
    if result.artifactID != nil {
      error("result.artifact-forbidden", "\(label) result must not reference an artifact.")
    }
  }

  private mutating func validateQuarantine(
    _ testCase: TraceabilityCase,
    label: String,
    cases: [String: TraceabilityCase]
  ) {
    let prohibitedPrefixes = [
      "TEST-AX-", "TEST-BACKUP-", "TEST-CLOUD-", "TEST-IMPORT-", "TEST-MIGRATION-",
      "TEST-PRIVACY-", "TEST-REPO-", "TEST-SEC-", "TEST-TRAKT-",
    ]
    if prohibitedPrefixes.contains(where: testCase.stableID.hasPrefix) {
      error("quarantine.prohibited-family", "\(label) belongs to a nonquarantinable family.")
    }
    if testCase.result.infrastructureFlakeEvidence.map(Self.isBlank) ?? true {
      error(
        "quarantine.infrastructure-proof-required",
        "\(label) quarantine must identify the proven infrastructure flake."
      )
    }
    guard let owner = testCase.result.owner, !Self.isBlank(owner) else {
      error("quarantine.owner-required", "\(label) quarantine lacks an owner.")
      validateQuarantineExpiry(testCase.result.expiresAt, label: label)
      validateQuarantineReplacement(testCase, label: label, cases: cases)
      return
    }
    validateQuarantineExpiry(testCase.result.expiresAt, label: label)
    validateQuarantineReplacement(testCase, label: label, cases: cases)
  }

  private mutating func validateQuarantineExpiry(_ expiry: Date?, label: String) {
    guard let expiry, expiry > now, expiry <= now.addingTimeInterval(7 * 86_400) else {
      error("quarantine.expiry-invalid", "\(label) quarantine expiry must be within seven days.")
      return
    }
  }

  private mutating func validateQuarantineReplacement(
    _ testCase: TraceabilityCase,
    label: String,
    cases: [String: TraceabilityCase]
  ) {
    guard let key = testCase.result.replacementCaseKey, key != testCase.caseKey,
      let replacement = cases[key]
    else {
      error(
        "quarantine.replacement-required",
        "\(label) quarantine requires a distinct checked-in replacement case."
      )
      return
    }
    guard replacement.stableID == testCase.stableID,
      replacement.result.status == .pass,
      manifest.releaseScope.requiredTestIDs.contains(replacement.stableID)
    else {
      error(
        "quarantine.replacement-invalid",
        "\(label) replacement must be a passing release-blocking case."
      )
      return
    }
  }

  private mutating func validateParameterizedCases() {
    let groups = Dictionary(grouping: manifest.cases) {
      "\($0.implementation.sourceFile)#\($0.implementation.symbol)"
    }
    for (implementation, cases) in groups where cases.count > 1 {
      let parameterKeys = cases.compactMap(\.implementation.parameterKey)
      if parameterKeys.count != cases.count
        || parameterKeys.contains(where: Self.isBlank)
      {
        error(
          "parameter-key.required",
          "Shared implementation \(implementation) requires one nonblank parameterKey per case."
        )
      }
      if Set(parameterKeys).count != parameterKeys.count {
        error(
          "parameter-key.duplicate",
          "Shared implementation \(implementation) reuses a parameterKey."
        )
      }

      let evidencedCases = cases.filter {
        $0.result.status == .pass || $0.result.status == .fail
          || $0.result.status == .quarantined
      }
      let artifactIDs = evidencedCases.compactMap(\.result.artifactID)
      if artifactIDs.count == evidencedCases.count,
        Set(artifactIDs).count != artifactIDs.count
      {
        error(
          "parameter-artifact.collapsed",
          "Shared implementation \(implementation) collapses distinct cases into one artifact."
        )
      }
    }
  }

  private mutating func validateCompleteParentPartition(in specification: SpecificationIndex) {
    guard manifest.releaseScope.completeness == .completeApprovedSlice else { return }

    let required = Set(manifest.releaseScope.requiredTestIDs)
    let excluded = Set(manifest.releaseScope.excludedTests.map(\.stableID))
    for stableID in specification.tests.subtracting(required.union(excluded)).sorted() {
      error(
        "scope.parent-unaccounted",
        "Complete release scope does not account for \(stableID) as required or decision-excluded."
      )
    }
    for stableID in required.sorted()
    where !manifest.cases.contains(where: { $0.stableID == stableID }) {
      error(
        "scope.required-test-without-case",
        "Required parent \(stableID) has no checked-in child case."
      )
    }
  }

  private mutating func validateCoverageReview(in specification: SpecificationIndex) {
    guard manifest.releaseScope.completeness == .completeApprovedSlice else {
      if manifest.releaseScope.coverageReview != nil {
        error(
          "scope.coverage-review-premature",
          "Incomplete release scope cannot carry a complete coverage review."
        )
      }
      return
    }
    guard let review = manifest.releaseScope.coverageReview else {
      error(
        "scope.coverage-review-required",
        "Complete release scope requires reviewed branch-expansion evidence."
      )
      return
    }
    requireNonempty(review.reviewer, code: "scope.coverage-review.reviewer-blank")
    validateDecisionID(review.decisionReferenceID, in: specification)
    if review.decisionReferenceID != manifest.releaseScope.decisionID {
      error(
        "scope.coverage-review.decision-mismatch",
        "Coverage review decision must match the release-scope decision."
      )
    }
    if review.reviewedAt > now {
      error("scope.coverage-review.future", "Coverage review timestamp is in the future.")
    }
    if !Self.isSHA256(review.specificationSHA256) || !Self.isSHA256(review.scopeSHA256) {
      error("scope.coverage-review.digest-malformed", "Coverage review SHA-256 is malformed.")
      return
    }
    let specificationURL = repositoryRoot.appending(
      path: "Documentation/Product/08-test-and-release-strategy.md"
    )
    guard let specificationData = try? Data(contentsOf: specificationURL) else {
      error("scope.coverage-review.specification-unreadable", "Product 08 cannot be hashed.")
      return
    }
    let expectedSpecification = TraceabilityCoverageFingerprint.specification(specificationData)
    if review.specificationSHA256.lowercased() != expectedSpecification {
      error(
        "scope.coverage-review.specification-mismatch",
        "Coverage review does not bind the current Product 08 bytes."
      )
    }
    let expectedScope = TraceabilityCoverageFingerprint.scope(manifest)
    if review.scopeSHA256.lowercased() != expectedScope {
      error(
        "scope.coverage-review.scope-mismatch",
        "Coverage review does not bind the current scope and child definitions."
      )
    }
  }

  private mutating func validateDecisionID(
    _ decisionID: String,
    in specification: SpecificationIndex
  ) {
    if !specification.decisions.contains(decisionID) {
      error("decision.unknown", "Unknown decision ID \(decisionID).")
    }
  }

  private mutating func validateStatements(
    _ statements: [String],
    code: String,
    label: String
  ) {
    for statement in statements where Self.isBlank(statement) {
      error(code, "\(label) contains a blank statement.")
    }
  }

  private mutating func requireNonempty(
    _ value: String,
    code: String,
    label: String? = nil
  ) {
    if Self.isBlank(value) {
      error(code, [label, "value is blank"].compactMap { $0 }.joined(separator: ": "))
    }
  }

  private mutating func reportDuplicates(
    _ values: [String],
    code: String,
    label: String
  ) {
    var seen: Set<String> = []
    var reported: Set<String> = []
    for value in values where !seen.insert(value).inserted && reported.insert(value).inserted {
      error(code, "Duplicate \(label): \(value).")
    }
  }

  private mutating func error(_ code: String, _ message: String) {
    add(.error, code, message)
  }

  private mutating func warning(_ code: String, _ message: String) {
    add(.warning, code, message)
  }

  private mutating func add(
    _ severity: TraceabilityDiagnostic.Severity,
    _ code: String,
    _ message: String
  ) {
    diagnostics.append(.init(severity: severity, code: code, message: message))
  }

  private func safeRepositoryURL(for path: String) -> URL? {
    guard !Self.isBlank(path), !path.hasPrefix("/") else { return nil }
    let components = NSString(string: path).pathComponents
    guard !components.contains("..") else { return nil }

    let root = repositoryRoot.resolvingSymlinksInPath().standardizedFileURL
    let candidate = root.appending(path: path).standardizedFileURL
    let resolved = candidate.resolvingSymlinksInPath().standardizedFileURL
    let rootPrefix = root.path.hasSuffix("/") ? root.path : root.path + "/"
    guard resolved.path.hasPrefix(rootPrefix) else { return nil }
    return resolved
  }

  private static func isCaseKey(_ value: String) -> Bool {
    matchCount(pattern: #"^TEST-[A-Z0-9-]+/C[0-9]{3}$"#, in: value) == 1
  }

  private static func isSHA256(_ value: String) -> Bool {
    matchCount(pattern: #"^[A-Fa-f0-9]{64}$"#, in: value) == 1
  }

  private static func isBlank(_ value: String) -> Bool {
    value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  private static func isSymbolicLink(_ url: URL) -> Bool {
    (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true
  }

  private static func matchCount(pattern: String, in value: String) -> Int {
    guard let expression = try? NSRegularExpression(pattern: pattern) else { return 0 }
    return expression.numberOfMatches(
      in: value,
      range: NSRange(value.startIndex..<value.endIndex, in: value)
    )
  }
}

private struct SpecificationIndex {
  let tests: Set<String>
  let decisions: Set<String>
  let requirements: Set<String>
  let flows: Set<String>
  let dataOwners: Set<String>
  let accessibility: Set<String>
  let risks: Set<String>

  static func load(from repositoryRoot: URL) throws -> Self {
    func read(_ path: String) throws -> String {
      try String(
        contentsOf: repositoryRoot.appending(path: path),
        encoding: .utf8
      )
    }

    let decisionsDocument = try read("Documentation/Product/00-scope-and-decisions.md")
    let requirementsDocument = try read(
      "Documentation/Product/03-downtimed-information-architecture.md"
    )
    let dataDocument = try read("Documentation/Product/04-downtimed-domain-and-sync.md")
    let accessibilityDocument = try read(
      "Documentation/Product/07-accessibility-and-platform-matrix.md"
    )
    let testDocument = try read("Documentation/Product/08-test-and-release-strategy.md")
    let flowDocument = try read("Documentation/Product/09-downtimed-flow-atlas.md")

    return Self(
      tests: captures(pattern: #"\*\*(TEST-[A-Z0-9-]+)\*\*"#, in: testDocument),
      decisions: identifiers(prefix: "DEC", in: decisionsDocument),
      requirements: identifiers(prefix: "DT", in: requirementsDocument),
      flows: identifiers(prefix: "FLOW", in: requirementsDocument + "\n" + flowDocument),
      dataOwners: identifiers(prefix: "DATA", in: dataDocument),
      accessibility: identifiers(prefix: "AX", in: accessibilityDocument),
      risks: identifiers(
        prefix: "RISK",
        in: accessibilityDocument + "\n" + testDocument
      )
    )
  }

  private static func identifiers(prefix: String, in document: String) -> Set<String> {
    captures(pattern: "\\b(" + prefix + #"-[A-Z0-9-]+)\b"#, in: document)
  }

  private static func captures(pattern: String, in document: String) -> Set<String> {
    guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
    let range = NSRange(document.startIndex..<document.endIndex, in: document)
    return Set(
      expression.matches(in: document, range: range).compactMap { match in
        guard match.numberOfRanges > 1,
          let range = Range(match.range(at: 1), in: document)
        else { return nil }
        return String(document[range])
      })
  }
}

public enum TraceabilityCoverageFingerprint {
  public static func specification(_ data: Data) -> String {
    digest(data)
  }

  public static func scope(_ manifest: TraceabilityManifest) -> String {
    var fields: [String] = [
      "schemaVersion", String(manifest.schemaVersion),
      "suiteRevision", manifest.suiteRevision,
      "decisionID", manifest.releaseScope.decisionID,
      "branch", manifest.releaseScope.branch,
      "completeness", manifest.releaseScope.completeness.rawValue,
    ]
    appendSorted(manifest.releaseScope.unresolvedDecisionIDs, name: "unresolved", to: &fields)
    appendSorted(manifest.releaseScope.requiredTestIDs, name: "required", to: &fields)
    appendSorted(
      manifest.releaseScope.excludedTests.map {
        "\($0.stableID)\u{0}\($0.approvedDecisionID)"
      },
      name: "excluded",
      to: &fields
    )
    appendSorted(manifest.retiredCaseKeys, name: "retired", to: &fields)

    for testCase in manifest.cases.sorted(by: { $0.caseKey < $1.caseKey }) {
      fields.append(contentsOf: ["case", testCase.stableID, testCase.caseKey])
      appendSorted(testCase.traceability.requirements, name: "requirements", to: &fields)
      appendSorted(testCase.traceability.flows, name: "flows", to: &fields)
      appendSorted(testCase.traceability.dataOwners, name: "data", to: &fields)
      appendSorted(testCase.traceability.accessibility, name: "accessibility", to: &fields)
      appendSorted(testCase.traceability.risks, name: "risks", to: &fields)
      fields.append(contentsOf: [
        "storeVersion", testCase.preconditions.storeVersion,
        "accountState", testCase.preconditions.accountState,
        "network", testCase.preconditions.network,
        "permissions", testCase.preconditions.permissions,
        "locale", testCase.preconditions.locale,
        "clock", testCase.preconditions.clock,
        "fixtureVersion", testCase.preconditions.fixtureVersion,
        "deviceClass", testCase.preconditions.deviceClass,
        "actionKind", testCase.action.kind.rawValue,
      ])
      appendOrdered(testCase.action.steps, name: "action", to: &fields)
      appendSorted(testCase.oracle.persistedEvents, name: "persistedEvents", to: &fields)
      appendSorted(testCase.oracle.projections, name: "projections", to: &fields)
      appendSorted(testCase.oracle.outboxStates, name: "outboxStates", to: &fields)
      appendSorted(testCase.oracle.uiResults, name: "uiResults", to: &fields)
      appendSorted(testCase.oracle.focusResults, name: "focusResults", to: &fields)
      appendSorted(testCase.oracle.providerRequests, name: "providerRequests", to: &fields)
      appendSorted(
        testCase.oracle.forbiddenEffectsAbsent,
        name: "forbiddenEffectsAbsent",
        to: &fields
      )
      fields.append(contentsOf: [
        "failureKind", testCase.failureEvidence.kind.rawValue,
        "failureDetail", testCase.failureEvidence.detail,
        "platform", testCase.platform.rawValue,
        "testTarget", testCase.implementation.testTarget,
        "sourceFile", testCase.implementation.sourceFile,
        "symbol", testCase.implementation.symbol,
        "parameterKey", testCase.implementation.parameterKey ?? "",
      ])
      if testCase.result.status == .notIncluded {
        fields.append(contentsOf: [
          "scopeDisposition",
          "notIncluded:\(testCase.result.approvedDecisionID ?? "")",
        ])
      } else {
        fields.append(contentsOf: ["scopeDisposition", "included"])
      }
    }

    var bytes = Data()
    for field in fields {
      let value = Data(field.utf8)
      var length = UInt64(value.count).bigEndian
      withUnsafeBytes(of: &length) { bytes.append(contentsOf: $0) }
      bytes.append(value)
    }
    return digest(bytes)
  }

  private static func appendSorted(
    _ values: [String],
    name: String,
    to fields: inout [String]
  ) {
    appendOrdered(values.sorted(), name: name, to: &fields)
  }

  private static func appendOrdered(
    _ values: [String],
    name: String,
    to fields: inout [String]
  ) {
    fields.append(name)
    fields.append(String(values.count))
    fields.append(contentsOf: values)
  }

  private static func digest(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
  }
}
