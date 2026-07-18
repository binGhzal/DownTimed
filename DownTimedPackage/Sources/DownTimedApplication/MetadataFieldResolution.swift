public struct MetadataFieldCandidate<
  Value: Equatable & Sendable,
  Provenance: Equatable & Sendable
>: Equatable, Sendable {
  public let value: Value
  public let provenance: Provenance

  public init(
    value: Value,
    provenance: Provenance
  ) {
    self.value = value
    self.provenance = provenance
  }
}

public enum MetadataFieldSource: Equatable, Sendable {
  case userAuthored
  case canonicalDecision
  case acceptedImport
  case preferredProviderSnapshot
  case otherCurrentProviderSnapshot
  case localSnapshotFallback
}

public struct MetadataFieldSelection<
  Value: Equatable & Sendable,
  Provenance: Equatable & Sendable
>: Equatable, Sendable {
  public let value: Value
  public let source: MetadataFieldSource
  public let provenance: Provenance

  public init(
    value: Value,
    source: MetadataFieldSource,
    provenance: Provenance
  ) {
    self.value = value
    self.source = source
    self.provenance = provenance
  }
}

public enum MetadataFieldResolution<
  Value: Equatable & Sendable,
  Provenance: Equatable & Sendable
>: Equatable, Sendable {
  case selected(MetadataFieldSelection<Value, Provenance>)
  case unknown
}

public struct MetadataFieldResolutionCandidates<
  Value: Equatable & Sendable,
  Provenance: Equatable & Sendable
>: Equatable, Sendable {
  public let userAuthored: MetadataFieldCandidate<Value, Provenance>?
  public let canonicalDecision: MetadataFieldCandidate<Value, Provenance>?
  public let acceptedImport: MetadataFieldCandidate<Value, Provenance>?
  public let preferredProviderSnapshot: MetadataFieldCandidate<Value, Provenance>?
  public let otherCurrentProviderSnapshot: MetadataFieldCandidate<Value, Provenance>?
  public let localSnapshotFallback: MetadataFieldCandidate<Value, Provenance>?

  public init(
    userAuthored: MetadataFieldCandidate<Value, Provenance>? = nil,
    canonicalDecision: MetadataFieldCandidate<Value, Provenance>? = nil,
    acceptedImport: MetadataFieldCandidate<Value, Provenance>? = nil,
    preferredProviderSnapshot: MetadataFieldCandidate<Value, Provenance>? = nil,
    otherCurrentProviderSnapshot: MetadataFieldCandidate<Value, Provenance>? = nil,
    localSnapshotFallback: MetadataFieldCandidate<Value, Provenance>? = nil
  ) {
    self.userAuthored = userAuthored
    self.canonicalDecision = canonicalDecision
    self.acceptedImport = acceptedImport
    self.preferredProviderSnapshot = preferredProviderSnapshot
    self.otherCurrentProviderSnapshot = otherCurrentProviderSnapshot
    self.localSnapshotFallback = localSnapshotFallback
  }
}

public func resolveMetadataField<
  Value: Equatable & Sendable,
  Provenance: Equatable & Sendable
>(
  _ candidates: MetadataFieldResolutionCandidates<Value, Provenance>
) -> MetadataFieldResolution<Value, Provenance> {
  // Provider eligibility, locale, cache policy, and same-tier ranking happen
  // before this boundary. Only the locked cross-tier authority order belongs here.
  // A reset override is omitted here so the next eligible source becomes effective.
  if let candidate = candidates.userAuthored {
    return selected(candidate, source: .userAuthored)
  }
  if let candidate = candidates.canonicalDecision {
    return selected(candidate, source: .canonicalDecision)
  }
  if let candidate = candidates.acceptedImport {
    return selected(candidate, source: .acceptedImport)
  }
  if let candidate = candidates.preferredProviderSnapshot {
    return selected(candidate, source: .preferredProviderSnapshot)
  }
  if let candidate = candidates.otherCurrentProviderSnapshot {
    return selected(candidate, source: .otherCurrentProviderSnapshot)
  }
  if let candidate = candidates.localSnapshotFallback {
    return selected(candidate, source: .localSnapshotFallback)
  }
  return .unknown
}

private func selected<
  Value: Equatable & Sendable,
  Provenance: Equatable & Sendable
>(
  _ candidate: MetadataFieldCandidate<Value, Provenance>,
  source: MetadataFieldSource
) -> MetadataFieldResolution<Value, Provenance> {
  .selected(
    MetadataFieldSelection(
      value: candidate.value,
      source: source,
      provenance: candidate.provenance
    )
  )
}
