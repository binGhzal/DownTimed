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
