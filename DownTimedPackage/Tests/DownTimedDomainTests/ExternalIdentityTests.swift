import Foundation
import Testing

@testable import DownTimedDomain

@Test func exactExternalIdentityPreservesEveryOpaqueComponentByteForByte() throws {
  let identity = ExternalIdentityKey(
    provider: try #require(ExternalIdentityProvider(rawValue: " Provider-A ")),
    namespace: try #require(ExternalIdentityNamespace(rawValue: " Namespace/EDITION ")),
    entityKind: try #require(ExternalIdentityEntityKind(rawValue: " Release.Kind ")),
    regionOrStorefront: ExternalIdentityRegionOrStorefront(rawValue: " ae-EN "),
    value: try #require(ExternalIdentityValue(rawValue: " HTTP://Example.test/ID%2Fab "))
  )

  #expect(identity.provider.rawValue == " Provider-A ")
  #expect(identity.namespace.rawValue == " Namespace/EDITION ")
  #expect(identity.entityKind.rawValue == " Release.Kind ")
  #expect(identity.regionOrStorefront?.rawValue == " ae-EN ")
  #expect(identity.value.rawValue == " HTTP://Example.test/ID%2Fab ")
}

@Test func exactExternalIdentityRejectsAnAbsentRequiredTupleComponent() {
  let provider: ExternalIdentityProvider? = ExternalIdentityProvider(rawValue: "")
  let namespace: ExternalIdentityNamespace? = ExternalIdentityNamespace(rawValue: "")
  let entityKind: ExternalIdentityEntityKind? = ExternalIdentityEntityKind(rawValue: "")
  let regionOrStorefront: ExternalIdentityRegionOrStorefront? =
    ExternalIdentityRegionOrStorefront(rawValue: "")
  let value: ExternalIdentityValue? = ExternalIdentityValue(rawValue: "")

  #expect(provider == nil)
  #expect(namespace == nil)
  #expect(entityKind == nil)
  #expect(regionOrStorefront == nil)
  #expect(value == nil)
}

@Test func exactExternalIdentityUsesTheCompleteTupleWithoutNormalization() throws {
  let baseline = try externalIdentity()

  #expect(
    baseline
      != (try externalIdentity(provider: "provider-b"))
  )
  #expect(
    baseline
      != (try externalIdentity(namespace: "namespace-b"))
  )
  #expect(
    baseline
      != (try externalIdentity(entityKind: "entity-b"))
  )
  #expect(baseline != (try externalIdentity(regionOrStorefront: "region-b")))
  #expect(baseline != (try externalIdentity(regionOrStorefront: nil)))
  #expect(baseline != (try externalIdentity(value: "value-b")))
  #expect(baseline != (try externalIdentity(provider: "Provider-A")))
}

@Test func exactExternalIdentityRoundTripsItsOpaqueTuple() throws {
  let identity = ExternalIdentityKey(
    provider: try #require(ExternalIdentityProvider(rawValue: " provider ")),
    namespace: try #require(ExternalIdentityNamespace(rawValue: " namespace ")),
    entityKind: try #require(ExternalIdentityEntityKind(rawValue: "ENTITY")),
    regionOrStorefront: nil,
    value: try #require(ExternalIdentityValue(rawValue: "Value"))
  )

  let encoded = try JSONEncoder().encode(identity)
  let decoded = try JSONDecoder().decode(ExternalIdentityKey.self, from: encoded)

  #expect(decoded == identity)
}

@Test func exactExternalIdentityRejectsEmptyComponentsWhenDecoding() {
  let encodedEmptyString = Data("\"\"".utf8)

  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(ExternalIdentityProvider.self, from: encodedEmptyString)
  }
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(ExternalIdentityNamespace.self, from: encodedEmptyString)
  }
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(ExternalIdentityEntityKind.self, from: encodedEmptyString)
  }
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(ExternalIdentityRegionOrStorefront.self, from: encodedEmptyString)
  }
  #expect(throws: DecodingError.self) {
    try JSONDecoder().decode(ExternalIdentityValue.self, from: encodedEmptyString)
  }
}

private func externalIdentity(
  provider: String = "provider-a",
  namespace: String = "namespace-a",
  entityKind: String = "entity-a",
  regionOrStorefront: String? = "region-a",
  value: String = "value-a"
) throws -> ExternalIdentityKey {
  try ExternalIdentityKey(
    provider: #require(ExternalIdentityProvider(rawValue: provider)),
    namespace: #require(ExternalIdentityNamespace(rawValue: namespace)),
    entityKind: #require(ExternalIdentityEntityKind(rawValue: entityKind)),
    regionOrStorefront: regionOrStorefront.map {
      try #require(ExternalIdentityRegionOrStorefront(rawValue: $0))
    },
    value: #require(ExternalIdentityValue(rawValue: value))
  )
}
