import Foundation

public struct TraceabilityManifest: Codable, Sendable {
  public var schemaVersion: Int
  public var suiteRevision: String
  public var releaseScope: TraceabilityReleaseScope
  public var cases: [TraceabilityCase]
  public var retiredCaseKeys: [String]
  public var artifacts: [TraceabilityArtifact]

  public init(
    schemaVersion: Int,
    suiteRevision: String,
    releaseScope: TraceabilityReleaseScope,
    cases: [TraceabilityCase],
    retiredCaseKeys: [String],
    artifacts: [TraceabilityArtifact]
  ) {
    self.schemaVersion = schemaVersion
    self.suiteRevision = suiteRevision
    self.releaseScope = releaseScope
    self.cases = cases
    self.retiredCaseKeys = retiredCaseKeys
    self.artifacts = artifacts
  }
}

public struct TraceabilityReleaseScope: Codable, Sendable {
  public enum Completeness: String, Codable, Sendable {
    case incompletePendingDecisions
    case completeApprovedSlice
  }

  public var decisionID: String
  public var branch: String
  public var completeness: Completeness
  public var unresolvedDecisionIDs: [String]
  public var requiredTestIDs: [String]
  public var excludedTests: [TraceabilityParentExclusion]
  public var coverageReview: TraceabilityCoverageReview?

  public init(
    decisionID: String,
    branch: String,
    completeness: Completeness,
    unresolvedDecisionIDs: [String],
    requiredTestIDs: [String],
    excludedTests: [TraceabilityParentExclusion] = [],
    coverageReview: TraceabilityCoverageReview? = nil
  ) {
    self.decisionID = decisionID
    self.branch = branch
    self.completeness = completeness
    self.unresolvedDecisionIDs = unresolvedDecisionIDs
    self.requiredTestIDs = requiredTestIDs
    self.excludedTests = excludedTests
    self.coverageReview = coverageReview
  }
}

public struct TraceabilityCoverageReview: Codable, Sendable {
  public var specificationSHA256: String
  public var scopeSHA256: String
  public var reviewer: String
  public var reviewedAt: Date
  public var decisionReferenceID: String

  public init(
    specificationSHA256: String,
    scopeSHA256: String,
    reviewer: String,
    reviewedAt: Date,
    decisionReferenceID: String
  ) {
    self.specificationSHA256 = specificationSHA256
    self.scopeSHA256 = scopeSHA256
    self.reviewer = reviewer
    self.reviewedAt = reviewedAt
    self.decisionReferenceID = decisionReferenceID
  }
}

public struct TraceabilityParentExclusion: Codable, Sendable {
  public var stableID: String
  public var approvedDecisionID: String

  public init(stableID: String, approvedDecisionID: String) {
    self.stableID = stableID
    self.approvedDecisionID = approvedDecisionID
  }
}

public struct TraceabilityCase: Codable, Sendable {
  public var stableID: String
  public var caseKey: String
  public var traceability: TraceabilityLinks
  public var preconditions: TraceabilityPreconditions
  public var action: TraceabilityAction
  public var oracle: TraceabilityOracle
  public var failureEvidence: TraceabilityFailureEvidence
  public var platform: TraceabilityPlatform
  public var implementation: TraceabilityImplementation
  public var result: TraceabilityResult

  public init(
    stableID: String,
    caseKey: String,
    traceability: TraceabilityLinks,
    preconditions: TraceabilityPreconditions,
    action: TraceabilityAction,
    oracle: TraceabilityOracle,
    failureEvidence: TraceabilityFailureEvidence,
    platform: TraceabilityPlatform,
    implementation: TraceabilityImplementation,
    result: TraceabilityResult
  ) {
    self.stableID = stableID
    self.caseKey = caseKey
    self.traceability = traceability
    self.preconditions = preconditions
    self.action = action
    self.oracle = oracle
    self.failureEvidence = failureEvidence
    self.platform = platform
    self.implementation = implementation
    self.result = result
  }
}

public struct TraceabilityLinks: Codable, Sendable {
  public var requirements: [String]
  public var flows: [String]
  public var dataOwners: [String]
  public var accessibility: [String]
  public var risks: [String]

  public init(
    requirements: [String],
    flows: [String],
    dataOwners: [String],
    accessibility: [String],
    risks: [String]
  ) {
    self.requirements = requirements
    self.flows = flows
    self.dataOwners = dataOwners
    self.accessibility = accessibility
    self.risks = risks
  }
}

public struct TraceabilityPreconditions: Codable, Sendable {
  public var storeVersion: String
  public var accountState: String
  public var network: String
  public var permissions: String
  public var locale: String
  public var clock: String
  public var fixtureVersion: String
  public var deviceClass: String

  public init(
    storeVersion: String,
    accountState: String,
    network: String,
    permissions: String,
    locale: String,
    clock: String,
    fixtureVersion: String,
    deviceClass: String
  ) {
    self.storeVersion = storeVersion
    self.accountState = accountState
    self.network = network
    self.permissions = permissions
    self.locale = locale
    self.clock = clock
    self.fixtureVersion = fixtureVersion
    self.deviceClass = deviceClass
  }
}

public struct TraceabilityAction: Codable, Sendable {
  public enum Kind: String, Codable, Sendable {
    case semanticCommand
    case sequence
    case faultInjection
  }

  public var kind: Kind
  public var steps: [String]

  public init(kind: Kind, steps: [String]) {
    self.kind = kind
    self.steps = steps
  }
}

public struct TraceabilityOracle: Codable, Sendable {
  public var persistedEvents: [String]
  public var projections: [String]
  public var outboxStates: [String]
  public var uiResults: [String]
  public var focusResults: [String]
  public var providerRequests: [String]
  public var forbiddenEffectsAbsent: [String]

  public init(
    persistedEvents: [String] = [],
    projections: [String] = [],
    outboxStates: [String] = [],
    uiResults: [String] = [],
    focusResults: [String] = [],
    providerRequests: [String] = [],
    forbiddenEffectsAbsent: [String] = []
  ) {
    self.persistedEvents = persistedEvents
    self.projections = projections
    self.outboxStates = outboxStates
    self.uiResults = uiResults
    self.focusResults = focusResults
    self.providerRequests = providerRequests
    self.forbiddenEffectsAbsent = forbiddenEffectsAbsent
  }

  var allStatements: [String] {
    persistedEvents + projections + outboxStates + uiResults + focusResults
      + providerRequests + forbiddenEffectsAbsent
  }
}

public struct TraceabilityFailureEvidence: Codable, Sendable {
  public enum Kind: String, Codable, Sendable {
    case expectedRedAssertion
    case injectedFailure
  }

  public var kind: Kind
  public var detail: String

  public init(kind: Kind, detail: String) {
    self.kind = kind
    self.detail = detail
  }
}

public enum TraceabilityPlatform: String, Codable, Sendable {
  case unitHost
  case simulator
  case physicalIPhone
  case physicalIPad
  case carPlay
  case appExtension
  case controlledService
}

public struct TraceabilityImplementation: Codable, Sendable {
  public var testTarget: String
  public var sourceFile: String
  public var symbol: String
  public var parameterKey: String?

  public init(
    testTarget: String,
    sourceFile: String,
    symbol: String,
    parameterKey: String? = nil
  ) {
    self.testTarget = testTarget
    self.sourceFile = sourceFile
    self.symbol = symbol
    self.parameterKey = parameterKey
  }
}

public struct TraceabilityResult: Codable, Sendable {
  public enum Status: String, Codable, Sendable {
    case notRun
    case pass
    case fail
    case quarantined
    case notIncluded
  }

  public var status: Status
  public var artifactID: String?
  public var owner: String?
  public var expiresAt: Date?
  public var replacementCaseKey: String?
  public var approvedDecisionID: String?
  public var infrastructureFlakeEvidence: String?

  public init(
    status: Status,
    artifactID: String? = nil,
    owner: String? = nil,
    expiresAt: Date? = nil,
    replacementCaseKey: String? = nil,
    approvedDecisionID: String? = nil,
    infrastructureFlakeEvidence: String? = nil
  ) {
    self.status = status
    self.artifactID = artifactID
    self.owner = owner
    self.expiresAt = expiresAt
    self.replacementCaseKey = replacementCaseKey
    self.approvedDecisionID = approvedDecisionID
    self.infrastructureFlakeEvidence = infrastructureFlakeEvidence
  }
}

public struct TraceabilityArtifact: Codable, Sendable {
  public enum Kind: String, Codable, Sendable {
    case xctestResultBundle
    case migrationHash
    case fixtureHash
    case auditReport
    case redactedLog
    case screenshotSupplement
    case deviceRunRecord
  }

  public var id: String
  public var kind: Kind
  public var locator: String
  public var sha256: String
  public var sourceRevision: String
  public var generatedAt: Date
  public var platform: TraceabilityPlatform
  public var toolchain: String
  public var command: String

  public init(
    id: String,
    kind: Kind,
    locator: String,
    sha256: String,
    sourceRevision: String,
    generatedAt: Date,
    platform: TraceabilityPlatform,
    toolchain: String,
    command: String
  ) {
    self.id = id
    self.kind = kind
    self.locator = locator
    self.sha256 = sha256
    self.sourceRevision = sourceRevision
    self.generatedAt = generatedAt
    self.platform = platform
    self.toolchain = toolchain
    self.command = command
  }
}

public enum TraceabilityValidationMode: String, Codable, Sendable {
  case development
  case release
}

public struct TraceabilityDiagnostic: Equatable, Sendable {
  public enum Severity: String, Sendable {
    case warning
    case error
  }

  public let severity: Severity
  public let code: String
  public let message: String

  public init(severity: Severity, code: String, message: String) {
    self.severity = severity
    self.code = code
    self.message = message
  }
}

public struct TraceabilityValidationReport: Sendable {
  public let diagnostics: [TraceabilityDiagnostic]

  public init(diagnostics: [TraceabilityDiagnostic]) {
    self.diagnostics = diagnostics
  }

  public var hasErrors: Bool {
    diagnostics.contains { $0.severity == .error }
  }
}
