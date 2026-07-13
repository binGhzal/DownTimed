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
