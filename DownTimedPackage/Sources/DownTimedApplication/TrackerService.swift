import DownTimedDomain
import Foundation

public protocol TrackerQuerying: Sendable {
  func libraryHome() async throws -> LibraryHomeSnapshot
  func enjoying() async throws -> EnjoyingSnapshot
  func logbook() async throws -> LogbookSnapshot
}

public struct CaptureItemCommand: Equatable, Sendable {
  public let id: CommandID
  public let title: String
  public let kind: ContentKind

  public init(id: CommandID, title: String, kind: ContentKind) {
    self.id = id
    self.title = title
    self.kind = kind
  }
}

public struct CommandReceipt: Equatable, Sendable {
  public let commandID: CommandID
  public let itemID: LibraryItemID
  public let committedAt: Date

  public init(commandID: CommandID, itemID: LibraryItemID, committedAt: Date) {
    self.commandID = commandID
    self.itemID = itemID
    self.committedAt = committedAt
  }
}

public protocol TrackerCommanding: Sendable {
  func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt
}

public actor InMemoryTrackerService: TrackerQuerying, TrackerCommanding {
  private let referenceDate: Date
  private var librarySnapshot: LibraryHomeSnapshot
  private let enjoyingSnapshot: EnjoyingSnapshot
  private let logbookSnapshot: LogbookSnapshot
  private var receipts: [CommandID: CommandReceipt] = [:]

  public init(fixture: TrackerFixture) {
    referenceDate = fixture.referenceDate
    librarySnapshot = fixture.libraryHome
    enjoyingSnapshot = fixture.enjoying
    logbookSnapshot = fixture.logbook
  }

  public func libraryHome() async throws -> LibraryHomeSnapshot {
    librarySnapshot
  }

  public func enjoying() async throws -> EnjoyingSnapshot {
    enjoyingSnapshot
  }

  public func logbook() async throws -> LogbookSnapshot {
    logbookSnapshot
  }

  public func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt {
    if let receipt = receipts[command.id] {
      return receipt
    }

    let itemID = LibraryItemID(rawValue: command.id.rawValue)
    let item = MediaSummary(
      id: itemID,
      title: command.title,
      subtitle: "Added locally",
      detail: "Not started",
      kind: command.kind,
      progressFraction: nil,
      assetName: "captured-\(command.kind.rawValue)"
    )
    librarySnapshot = LibraryHomeSnapshot(
      upNext: librarySnapshot.upNext,
      lists: librarySnapshot.lists,
      recentlyActive: librarySnapshot.recentlyActive + [item]
    )

    let receipt = CommandReceipt(
      commandID: command.id,
      itemID: itemID,
      committedAt: referenceDate
    )
    receipts[command.id] = receipt
    return receipt
  }
}
