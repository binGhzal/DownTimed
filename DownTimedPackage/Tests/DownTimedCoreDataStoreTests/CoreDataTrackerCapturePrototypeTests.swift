import CoreData
import DownTimedApplication
import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Suite(.serialized)
struct CoreDataTrackerCapturePrototypeTests {
  @Test func capturePersistsAcrossReopenAndExactRetryReturnsOriginalReceipt() async throws {
    let location = try CoreDataCaptureStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_096_000.125)
    let command = CaptureItemCommand(
      id: coreDataCommandID("000000000D01"),
      title: "Signal Through Glass",
      kind: .book
    )

    let originalReceipt: CommandReceipt
    do {
      let store = try CoreDataTrackerStore.open(
        storeURL: location.storeURL,
        now: { committedAt }
      )
      originalReceipt = try await store.capture(command)
      try await store.close()
    }

    let retriedAt = committedAt.addingTimeInterval(900)
    let reopened = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { retriedAt }
    )
    let replayedReceipt = try await reopened.capture(command)
    try await reopened.close()

    #expect(replayedReceipt == originalReceipt)
    #expect(originalReceipt.commandID == command.id)
    #expect(originalReceipt.itemID.rawValue == command.id.rawValue)
    #expect(originalReceipt.committedAt == committedAt)

    let repository = try CoreDataTrackerProjectionRepository.open(
      storeURL: location.storeURL,
      referenceDate: retriedAt,
      timeZone: TimeZone(secondsFromGMT: 0)!
    )
    defer { try? repository.close() }
    let library = try await repository.libraryHome()

    #expect(library.recentlyActive.count == 1)
    #expect(library.recentlyActive.first?.itemID == originalReceipt.itemID)
    #expect(library.recentlyActive.first?.title == command.title)
    #expect(library.recentlyActive.first?.kind == command.kind)
    #expect(try location.rowCount(entityName: "TrackerOperation") == 1)
  }

  @Test func changedCapturePayloadConflictsWithoutExtraMutation() async throws {
    let location = try CoreDataCaptureStoreLocation()
    defer { location.remove() }
    let commandID = coreDataCommandID("000000000D02")
    let original = CaptureItemCommand(
      id: commandID,
      title: "First Shape",
      kind: .movie
    )

    do {
      let store = try CoreDataTrackerStore.open(
        storeURL: location.storeURL,
        now: { Date(timeIntervalSince1970: 1_784_096_100) }
      )
      _ = try await store.capture(original)
      try await store.close()
    }

    let reopened = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { Date(timeIntervalSince1970: 1_784_096_200) }
    )
    await #expect(throws: TrackerCommandError.idempotencyConflict(commandID)) {
      try await reopened.capture(
        CaptureItemCommand(id: commandID, title: "Second Shape", kind: .game)
      )
    }
    try await reopened.close()

    #expect(try location.rowCount(entityName: "LibraryItem") == 1)
    #expect(try location.rowCount(entityName: "TrackerOperation") == 1)
  }

  @Test func exactReplayDoesNotConsultTheCurrentClock() async throws {
    let location = try CoreDataCaptureStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_096_300)
    let command = CaptureItemCommand(
      id: coreDataCommandID("000000000D03"),
      title: "Clockless Replay",
      kind: .podcast
    )

    let original: CommandReceipt
    do {
      let store = try CoreDataTrackerStore.open(
        storeURL: location.storeURL,
        now: { committedAt }
      )
      original = try await store.capture(command)
      try await store.close()
    }

    let reopened = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { Date(timeIntervalSinceReferenceDate: .nan) }
    )
    let replayed = try await reopened.capture(command)
    try await reopened.close()

    #expect(replayed == original)
  }

  @Test func captureProjectsTheSameMeaningAsTheApplicationContract() async throws {
    let location = try CoreDataCaptureStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_096_400)
    let command = CaptureItemCommand(
      id: coreDataCommandID("000000000D04"),
      title: "A Clear Beginning",
      kind: .audiobook
    )

    let store = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { committedAt }
    )
    _ = try await store.capture(command)
    try await store.close()

    let repository = try CoreDataTrackerProjectionRepository.open(
      storeURL: location.storeURL,
      referenceDate: committedAt,
      timeZone: TimeZone(secondsFromGMT: 0)!
    )
    defer { try? repository.close() }
    let item = try #require(try await repository.libraryHome().recentlyActive.first)

    #expect(item.subtitle == "Added locally")
    #expect(item.detail == "Not started")
    #expect(item.assetName == "captured-audiobook")
  }

  @Test func replayRejectsAnOperationWhoseReferencedItemIsMissing() async throws {
    let location = try CoreDataCaptureStoreLocation()
    defer { location.remove() }
    let command = CaptureItemCommand(
      id: coreDataCommandID("000000000D05"),
      title: "Orphaned Receipt",
      kind: .album
    )

    do {
      let store = try CoreDataTrackerStore.open(
        storeURL: location.storeURL,
        now: { Date(timeIntervalSince1970: 1_784_096_500) }
      )
      _ = try await store.capture(command)
      try await store.close()
    }
    try location.deleteLibraryItem(id: command.id.rawValue)

    let reopened = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { Date(timeIntervalSince1970: 1_784_096_600) }
    )
    await #expect(throws: CoreDataTrackerStoreError.corruptStore) {
      try await reopened.capture(command)
    }
    try await reopened.close()
  }

  @Test func concurrentExactCaptureAcrossStoreInstancesConvergesOnOneReceipt() async throws {
    let location = try CoreDataCaptureStoreLocation()
    defer { location.remove() }
    let committedAt = Date(timeIntervalSince1970: 1_784_096_700)
    let clock = TwoPartyClock(date: committedAt)
    let command = CaptureItemCommand(
      id: coreDataCommandID("000000000D06"),
      title: "One Durable Result",
      kind: .television
    )
    let first = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { clock.read() }
    )
    let second = try CoreDataTrackerStore.open(
      storeURL: location.storeURL,
      now: { clock.read() }
    )

    do {
      async let firstReceipt = first.capture(command)
      async let secondReceipt = second.capture(command)
      let receipts = try await (firstReceipt, secondReceipt)

      #expect(receipts.0 == receipts.1)
      #expect(receipts.0.committedAt == committedAt)
      try await first.close()
      try await second.close()
    } catch {
      try? await first.close()
      try? await second.close()
      throw error
    }

    #expect(try location.rowCount(entityName: "LibraryItem") == 1)
    #expect(try location.rowCount(entityName: "TrackerOperation") == 1)
  }
}

private final class CoreDataCaptureStoreLocation {
  let directory: URL
  let storeURL: URL

  init() throws {
    directory = URL(filePath: "/private/tmp", directoryHint: .isDirectory)
      .appending(
        path: "DownTimedCoreDataCaptureTests-\(UUID().uuidString)",
        directoryHint: .isDirectory
      )
    storeURL = directory.appending(path: "DownTimed.sqlite")
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: true
    )
  }

  func rowCount(entityName: String) throws -> Int {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: true)
    defer { try? stack.close() }
    return try stack.context.performAndWait {
      try stack.context.count(
        for: NSFetchRequest<NSFetchRequestResult>(entityName: entityName)
      )
    }
  }

  func deleteLibraryItem(id: UUID) throws {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let stack = try CoreDataStoreStack.open(model: model, url: storeURL, readOnly: false)
    defer { try? stack.close() }
    try stack.context.performAndWait {
      let request = NSFetchRequest<NSManagedObject>(entityName: "LibraryItem")
      request.predicate = NSPredicate(format: "id == %@", id as NSUUID)
      let rows = try stack.context.fetch(request)
      for row in rows {
        stack.context.delete(row)
      }
      try stack.context.save()
    }
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }
}

private func coreDataCommandID(_ suffix: String) -> CommandID {
  CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
}

private final class TwoPartyClock: @unchecked Sendable {
  private let condition = NSCondition()
  private let date: Date
  private var arrivals = 0

  init(date: Date) {
    self.date = date
  }

  func read() -> Date {
    condition.lock()
    arrivals += 1
    if arrivals < 2 {
      while arrivals < 2 {
        condition.wait()
      }
    } else {
      condition.broadcast()
    }
    condition.unlock()
    return date
  }
}
