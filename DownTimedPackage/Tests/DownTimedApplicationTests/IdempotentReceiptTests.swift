import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedApplication

@Test func repeatedCommandIDReturnsTheOriginalReceipt() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let command = CaptureItemCommand(
    id: CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000901")!),
    title: "Signal in the Reeds",
    kind: .book
  )

  let first = try await service.capture(command)
  let second = try await service.capture(command)

  #expect(second == first)
  #expect(first.commandID == command.id)
  #expect(first.itemID.rawValue == command.id.rawValue)
  #expect(first.committedAt == PreviewFixture.canonical.referenceDate)
  #expect(
    try await service.libraryHome().recentlyActive.filter {
      $0.title == command.title
    }.count == 1
  )
}

@Test func repeatedCommandIDRejectsAConflictingPayloadBeforeMutation() async throws {
  let service = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let commandID = CommandID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000902")!)
  let original = CaptureItemCommand(
    id: commandID,
    title: "First Signal",
    kind: .book
  )
  let conflictingRetry = CaptureItemCommand(
    id: commandID,
    title: "Second Signal",
    kind: .movie
  )

  let originalReceipt = try await service.capture(original)
  await #expect(throws: TrackerCommandError.idempotencyConflict(commandID)) {
    try await service.capture(conflictingRetry)
  }
  let recentlyActive = try await service.libraryHome().recentlyActive

  #expect(recentlyActive.filter { $0.itemID == originalReceipt.itemID }.count == 1)
  #expect(recentlyActive.contains { $0.title == original.title && $0.kind == original.kind })
  #expect(!recentlyActive.contains { $0.title == conflictingRetry.title })
}

@Test func invalidServiceClockCannotPartiallyApplyAnInMemoryCommand() async throws {
  let service = InMemoryTrackerService(
    fixture: PreviewFixture.canonical,
    now: { Date(timeIntervalSinceReferenceDate: .infinity) }
  )
  let command = CaptureItemCommand(
    id: CommandID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000903")!),
    title: "Never Partially Added",
    kind: .book
  )
  let libraryBefore = try await service.libraryHome()
  let enjoyingBefore = try await service.enjoying()

  await #expect(throws: InMemoryTrackerServiceError.corruptFixture) {
    try await service.capture(command)
  }

  #expect(try await service.libraryHome() == libraryBefore)
  #expect(try await service.enjoying() == enjoyingBefore)
  #expect(
    try await service.libraryItemDetail(
      id: LibraryItemID(rawValue: command.id.rawValue)
    ) == nil
  )
}
