import DownTimedDomain
import Foundation
import Testing

@Test func manualCaptureTitleTrimsOnlyEdgesAndRejectsEmptyInput() throws {
  #expect(ManualCaptureTitle(rawValue: " \n\t ") == nil)

  let title = try #require(ManualCaptureTitle(rawValue: "  The   Long Way  "))
  #expect(title.rawValue == "The   Long Way")

  let deliberatelyLong = String(repeating: "A", count: 10_000)
  #expect(ManualCaptureTitle(rawValue: deliberatelyLong)?.rawValue == deliberatelyLong)
}

@Test func distinctInstanceReasonIsExplicitTrimmedAndNonempty() throws {
  #expect(CaptureDistinctInstanceReason(rawValue: "  ") == nil)

  let reason = try #require(
    CaptureDistinctInstanceReason(rawValue: "  Director's cut on disc  ")
  )
  #expect(reason.rawValue == "Director's cut on disc")
}

@Test func onlyRegularListsAcceptStoredMembership() {
  #expect(DowntimeListKind.todo.acceptsExplicitPlacement)
  #expect(DowntimeListKind.collection.acceptsExplicitPlacement)
  #expect(DowntimeListKind.smart.acceptsExplicitPlacement == false)
}

@Test func capturePlacementOwnsExactlyOnePreallocatedChildIdentity() throws {
  let pileID = PileEntryID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000111")!
  )
  let listID = ListID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000112")!
  )
  let listEntryID = ListEntryID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000113")!
  )
  let listPlacement = try #require(
    CaptureListPlacement(
      listID: listID,
      entryID: listEntryID,
      expectedListRevision: 2
    )
  )

  #expect(CapturePlacement.pile(entryID: pileID).pileEntryID == pileID)
  #expect(CapturePlacement.pile(entryID: pileID).listEntryID == nil)
  #expect(CapturePlacement.list(listPlacement).listID == listID)
  #expect(CapturePlacement.list(listPlacement).listEntryID == listEntryID)
  #expect(CapturePlacement.list(listPlacement).expectedListRevision == 2)
  #expect(CapturePlacement.none.pileEntryID == nil)
  #expect(CapturePlacement.none.listID == nil)
}

@Test func listCapturePlacementFreezesANonnegativeDestinationRevision() throws {
  let listID = ListID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000114")!
  )
  let entryID = ListEntryID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000115")!
  )

  #expect(
    CaptureListPlacement(
      listID: listID,
      entryID: entryID,
      expectedListRevision: -1
    ) == nil
  )
  let placement = try #require(
    CaptureListPlacement(
      listID: listID,
      entryID: entryID,
      expectedListRevision: 7
    )
  )
  #expect(placement.listID == listID)
  #expect(placement.entryID == entryID)
  #expect(placement.expectedListRevision == 7)
}

@Test func capturePostActionCarriesOnlyItsDeterministicChild() throws {
  let sessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000121")!
  )
  let logEventID = LogEventID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000122")!
  )
  let day = try #require(LocalDate(year: 2026, month: 7, day: 14))
  let zone = try #require(TimeZoneID(rawValue: "Asia/Dubai"))

  let start = CapturePostAction.startJustEnjoying(
    sessionID: sessionID,
    effectiveAt: Date(timeIntervalSince1970: 1_783_990_800)
  )
  let quickLog = CapturePostAction.quickLog(
    logEventID: logEventID,
    occurrence: .localDate(day, selectedIn: zone)
  )

  #expect(start.sessionID == sessionID)
  #expect(start.logEventID == nil)
  #expect(quickLog.sessionID == nil)
  #expect(quickLog.logEventID == logEventID)
  #expect(CapturePostAction.none.sessionID == nil)
  #expect(CapturePostAction.none.logEventID == nil)
}
