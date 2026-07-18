import Testing

@testable import DownTimedApplication

private typealias TestCandidate = MetadataFieldCandidate<String, String>
private typealias TestCandidates = MetadataFieldResolutionCandidates<String, String>
private typealias TestResolution = MetadataFieldResolution<String, String>

@Test func userAuthoredMetadataWinsAndPreservesItsExactProvenance() {
  let candidates = TestCandidates(
    userAuthored: candidate("Personal title", provenance: "override:7"),
    canonicalDecision: candidate("Canonical title", provenance: "event:3"),
    acceptedImport: candidate("Imported title", provenance: "import:4"),
    preferredProviderSnapshot: candidate("Preferred title", provenance: "provider:a"),
    otherCurrentProviderSnapshot: candidate("Other title", provenance: "provider:b"),
    localSnapshotFallback: candidate("Cached title", provenance: "snapshot:2")
  )

  #expect(
    resolveMetadataField(candidates)
      == selected("Personal title", source: .userAuthored, provenance: "override:7")
  )
}

@Test func resetUserOverrideFallsBackToProviderMetadata() {
  let candidates = TestCandidates(
    preferredProviderSnapshot: candidate("Provider title", provenance: "provider:a")
  )

  #expect(
    resolveMetadataField(candidates)
      == selected(
        "Provider title",
        source: .preferredProviderSnapshot,
        provenance: "provider:a"
      )
  )
}

@Test func canonicalDecisionOutranksAcceptedImportAndProviderMetadata() {
  let candidates = TestCandidates(
    canonicalDecision: candidate("Canonical title", provenance: "event:3"),
    acceptedImport: candidate("Imported title", provenance: "import:4"),
    preferredProviderSnapshot: candidate("Provider title", provenance: "provider:a")
  )

  #expect(
    resolveMetadataField(candidates)
      == selected("Canonical title", source: .canonicalDecision, provenance: "event:3")
  )
}

@Test func acceptedImportOutranksEveryProviderLayer() {
  let candidates = TestCandidates(
    acceptedImport: candidate("Imported title", provenance: "import:4"),
    preferredProviderSnapshot: candidate("Preferred title", provenance: "provider:a"),
    otherCurrentProviderSnapshot: candidate("Other title", provenance: "provider:b"),
    localSnapshotFallback: candidate("Cached title", provenance: "snapshot:2")
  )

  #expect(
    resolveMetadataField(candidates)
      == selected("Imported title", source: .acceptedImport, provenance: "import:4")
  )
}

@Test func prefilteredProviderLayersFollowTheLockedOrder() {
  let preferred = TestCandidates(
    preferredProviderSnapshot: candidate("Preferred title", provenance: "provider:a"),
    otherCurrentProviderSnapshot: candidate("Other title", provenance: "provider:b"),
    localSnapshotFallback: candidate("Cached title", provenance: "snapshot:2")
  )
  let otherCurrent = TestCandidates(
    otherCurrentProviderSnapshot: candidate("Other title", provenance: "provider:b"),
    localSnapshotFallback: candidate("Cached title", provenance: "snapshot:2")
  )

  #expect(
    resolveMetadataField(preferred)
      == selected(
        "Preferred title",
        source: .preferredProviderSnapshot,
        provenance: "provider:a"
      )
  )
  #expect(
    resolveMetadataField(otherCurrent)
      == selected(
        "Other title",
        source: .otherCurrentProviderSnapshot,
        provenance: "provider:b"
      )
  )
}

@Test func localSnapshotFallbackPreservesCurrentOrLastKnownProvenance() {
  let current = TestCandidates(
    localSnapshotFallback: candidate(
      "Current cached title",
      provenance: "snapshot:current:2"
    )
  )
  let lastKnown = TestCandidates(
    localSnapshotFallback: candidate(
      "Last-known title",
      provenance: "snapshot:last-known:1"
    )
  )

  #expect(
    resolveMetadataField(current)
      == selected(
        "Current cached title",
        source: .localSnapshotFallback,
        provenance: "snapshot:current:2"
      )
  )
  #expect(
    resolveMetadataField(lastKnown)
      == selected(
        "Last-known title",
        source: .localSnapshotFallback,
        provenance: "snapshot:last-known:1"
      )
  )
  #expect(resolveMetadataField(TestCandidates()) == TestResolution.unknown)
}

@Test func equalValuesKeepTheHighestAuthorityProvenance() {
  let candidates = TestCandidates(
    acceptedImport: candidate("Same title", provenance: "import:4"),
    preferredProviderSnapshot: candidate("Same title", provenance: "provider:a")
  )

  #expect(
    resolveMetadataField(candidates)
      == selected("Same title", source: .acceptedImport, provenance: "import:4")
  )
}

@Test func providerRefreshCannotDisplaceAnActiveUserAuthoredValue() {
  let beforeRefresh = TestCandidates(
    userAuthored: candidate("Personal title", provenance: "override:7"),
    preferredProviderSnapshot: candidate("Old provider title", provenance: "provider:a:1")
  )
  let afterRefresh = TestCandidates(
    userAuthored: candidate("Personal title", provenance: "override:7"),
    preferredProviderSnapshot: candidate("New provider title", provenance: "provider:a:2")
  )

  #expect(resolveMetadataField(beforeRefresh) == resolveMetadataField(afterRefresh))
}

private func candidate(_ value: String, provenance: String) -> TestCandidate {
  TestCandidate(value: value, provenance: provenance)
}

private func selected(
  _ value: String,
  source: MetadataFieldSource,
  provenance: String
) -> TestResolution {
  .selected(
    MetadataFieldSelection(
      value: value,
      source: source,
      provenance: provenance
    )
  )
}
