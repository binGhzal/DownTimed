import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedApplication

@Test func noExactIdentityOwnerLeavesTheClaimUnclaimedForLaterEvaluation() {
  #expect(resolveExactIdentityOwners([]) == .unclaimed)
}

@Test func oneUniqueExactIdentityOwnerReusesItsCanonicalContentRecord() {
  let owner = contentRecordID("00000000-0000-0000-0000-000000000101")

  #expect(resolveExactIdentityOwners([owner, owner]) == .existing(owner))
}

@Test func splitExactIdentityClaimReturnsEveryUniqueOwnerInDeterministicOrder() throws {
  let first = contentRecordID("00000000-0000-0000-0000-000000000101")
  let second = contentRecordID("00000000-0000-0000-0000-000000000102")
  let third = contentRecordID("00000000-0000-0000-0000-000000000103")

  let forward = resolveExactIdentityOwners([third, first, second, first, third])
  let reverse = resolveExactIdentityOwners([second, third, first, second])

  #expect(forward == reverse)
  guard case .splitClaimReview(let review) = forward else {
    Issue.record("Multiple exact owners must require split-claim review.")
    return
  }
  #expect(review.ownerIDs == [first, second, third])
}

private func contentRecordID(_ rawValue: String) -> ContentRecordID {
  ContentRecordID(rawValue: UUID(uuidString: rawValue)!)
}
