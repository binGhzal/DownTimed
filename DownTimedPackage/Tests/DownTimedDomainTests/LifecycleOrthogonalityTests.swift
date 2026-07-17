import Foundation
import Testing

@testable import DownTimedDomain

@Test func filingAListEntryDoesNotChangeTrackingOrHistory() {
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000131")!
  )
  let listID = ListID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000132")!
  )
  let entryID = ListEntryID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000133")!
  )
  let item = TrackerItemState(
    libraryVisibility: .active,
    trackingState: .paused,
    logEventCount: 3
  )
  let placement = ListEntryPlacementState(
    id: entryID,
    listID: listID,
    itemID: itemID,
    state: .active
  )

  let updatedPlacement = placement.settingState(.completed)

  #expect(updatedPlacement.state == .completed)
  #expect(updatedPlacement.id == entryID)
  #expect(updatedPlacement.listID == listID)
  #expect(updatedPlacement.itemID == itemID)
  #expect(item.libraryVisibility == .active)
  #expect(item.trackingState == .paused)
  #expect(item.logEventCount == 3)
}
