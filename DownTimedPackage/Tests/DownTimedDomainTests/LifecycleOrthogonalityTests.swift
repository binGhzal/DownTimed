import Testing
@testable import DownTimedDomain

@Test func filingAListEntryDoesNotChangeTrackingOrHistory() {
  let initial = TrackerItemState(
    libraryVisibility: .active,
    listEntryState: .active,
    trackingState: .paused,
    logEventCount: 3
  )
  let updated = initial.settingListEntryState(.completed)
  #expect(updated.listEntryState == .completed)
  #expect(updated.libraryVisibility == .active)
  #expect(updated.trackingState == .paused)
  #expect(updated.logEventCount == 3)
}
