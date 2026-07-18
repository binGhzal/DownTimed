import DownTimedDomain

public struct ExactIdentitySplitClaimReview: Equatable, Sendable {
  public let ownerIDs: [ContentRecordID]
}

public enum ExactIdentityOwnerResolution: Equatable, Sendable {
  case unclaimed
  case existing(ContentRecordID)
  case splitClaimReview(ExactIdentitySplitClaimReview)
}

public func resolveExactIdentityOwners(
  _ ownerIDs: [ContentRecordID]
) -> ExactIdentityOwnerResolution {
  let uniqueOwnerIDs = Set(ownerIDs).sorted {
    $0.rawValue.uuidString < $1.rawValue.uuidString
  }

  switch uniqueOwnerIDs.count {
  case 0:
    return .unclaimed
  case 1:
    return .existing(uniqueOwnerIDs[0])
  default:
    return .splitClaimReview(
      ExactIdentitySplitClaimReview(ownerIDs: uniqueOwnerIDs)
    )
  }
}
