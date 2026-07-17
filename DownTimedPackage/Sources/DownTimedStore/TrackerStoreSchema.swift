import DownTimedDomain
import Foundation
import SwiftData

enum TrackerSchemaV1: VersionedSchema {
  static let versionIdentifier = Schema.Version(1, 0, 0)

  static var models: [any PersistentModel.Type] {
    [LibraryItem.self, TrackingSession.self, LogEvent.self, Operation.self]
  }

  @Model
  final class LibraryItem {
    @Attribute(.unique) var id: UUID
    var title: String
    var kindRawValue: String
    var trackingLifecycleRevision: Int
    var createdAt: Date
    var updatedAt: Date

    init(
      id: UUID,
      title: String,
      kindRawValue: String,
      trackingLifecycleRevision: Int,
      createdAt: Date,
      updatedAt: Date
    ) {
      self.id = id
      self.title = title
      self.kindRawValue = kindRawValue
      self.trackingLifecycleRevision = trackingLifecycleRevision
      self.createdAt = createdAt
      self.updatedAt = updatedAt
    }
  }

  @Model
  final class TrackingSession {
    @Attribute(.unique) var id: UUID
    var itemID: UUID
    var modeRawValue: String
    var stateRawValue: String
    var startDate: Date
    var lifecycleRevision: Int
    var createdAt: Date

    init(
      id: UUID,
      itemID: UUID,
      modeRawValue: String,
      stateRawValue: String,
      startDate: Date,
      lifecycleRevision: Int,
      createdAt: Date
    ) {
      self.id = id
      self.itemID = itemID
      self.modeRawValue = modeRawValue
      self.stateRawValue = stateRawValue
      self.startDate = startDate
      self.lifecycleRevision = lifecycleRevision
      self.createdAt = createdAt
    }
  }

  @Model
  final class LogEvent {
    @Attribute(.unique) var id: UUID
    var itemID: UUID
    var title: String
    var eventDescription: String
    var kindRawValue: String
    var assetName: String
    var occurredAt: Date
    var recordedAt: Date

    init(
      id: UUID,
      itemID: UUID,
      title: String,
      eventDescription: String,
      kindRawValue: String,
      assetName: String,
      occurredAt: Date,
      recordedAt: Date
    ) {
      self.id = id
      self.itemID = itemID
      self.title = title
      self.eventDescription = eventDescription
      self.kindRawValue = kindRawValue
      self.assetName = assetName
      self.occurredAt = occurredAt
      self.recordedAt = recordedAt
    }
  }

  @Model
  final class Operation {
    @Attribute(.unique) var id: UUID
    var envelopeVersion: Int
    var commandKindRawValue: String
    var commandTitle: String?
    var commandContentKindRawValue: String?
    var commandItemID: UUID?
    var commandBaseRevision: Int?
    var commandEffectiveAt: Date?
    var commandModeRawValue: String?
    var commandOccurredAt: Date?
    var outcomeKindRawValue: String
    var failureKindRawValue: String?
    var failureItemID: UUID?
    var failureExpectedRevision: Int?
    var failureActualRevision: Int?
    var failureSessionID: UUID?
    var receiptItemID: UUID?
    var receiptSessionID: UUID?
    var receiptLogEventID: UUID?
    var receiptCommittedAt: Date
    var receiptItemTitle: String?
    var receiptItemSubtitle: String?
    var receiptItemDetail: String?
    var receiptItemKindRawValue: String?
    var receiptItemProgressFraction: Double?
    var receiptItemAssetName: String?
    var receiptItemTrackingRevision: Int?

    init(
      id: UUID,
      envelopeVersion: Int = 1,
      commandKindRawValue: String,
      commandTitle: String? = nil,
      commandContentKindRawValue: String? = nil,
      commandItemID: UUID? = nil,
      commandBaseRevision: Int? = nil,
      commandEffectiveAt: Date? = nil,
      commandModeRawValue: String? = nil,
      commandOccurredAt: Date? = nil,
      outcomeKindRawValue: String,
      failureKindRawValue: String? = nil,
      failureItemID: UUID? = nil,
      failureExpectedRevision: Int? = nil,
      failureActualRevision: Int? = nil,
      failureSessionID: UUID? = nil,
      receiptItemID: UUID? = nil,
      receiptSessionID: UUID? = nil,
      receiptLogEventID: UUID? = nil,
      receiptCommittedAt: Date,
      receiptItemTitle: String? = nil,
      receiptItemSubtitle: String? = nil,
      receiptItemDetail: String? = nil,
      receiptItemKindRawValue: String? = nil,
      receiptItemProgressFraction: Double? = nil,
      receiptItemAssetName: String? = nil,
      receiptItemTrackingRevision: Int? = nil
    ) {
      self.id = id
      self.envelopeVersion = envelopeVersion
      self.commandKindRawValue = commandKindRawValue
      self.commandTitle = commandTitle
      self.commandContentKindRawValue = commandContentKindRawValue
      self.commandItemID = commandItemID
      self.commandBaseRevision = commandBaseRevision
      self.commandEffectiveAt = commandEffectiveAt
      self.commandModeRawValue = commandModeRawValue
      self.commandOccurredAt = commandOccurredAt
      self.outcomeKindRawValue = outcomeKindRawValue
      self.failureKindRawValue = failureKindRawValue
      self.failureItemID = failureItemID
      self.failureExpectedRevision = failureExpectedRevision
      self.failureActualRevision = failureActualRevision
      self.failureSessionID = failureSessionID
      self.receiptItemID = receiptItemID
      self.receiptSessionID = receiptSessionID
      self.receiptLogEventID = receiptLogEventID
      self.receiptCommittedAt = receiptCommittedAt
      self.receiptItemTitle = receiptItemTitle
      self.receiptItemSubtitle = receiptItemSubtitle
      self.receiptItemDetail = receiptItemDetail
      self.receiptItemKindRawValue = receiptItemKindRawValue
      self.receiptItemProgressFraction = receiptItemProgressFraction
      self.receiptItemAssetName = receiptItemAssetName
      self.receiptItemTrackingRevision = receiptItemTrackingRevision
    }
  }
}

enum TrackerSchemaV2: VersionedSchema {
  static let versionIdentifier = Schema.Version(2, 0, 0)

  static var models: [any PersistentModel.Type] {
    [
      LibraryItem.self, TrackingSession.self, LogEvent.self, Operation.self,
      SessionLifecycleEvent.self,
    ]
  }

  typealias LibraryItem = TrackerSchemaV1.LibraryItem
  typealias LogEvent = TrackerSchemaV1.LogEvent

  @Model
  final class TrackingSession {
    @Attribute(.unique) var id: UUID
    var itemID: UUID
    var modeRawValue: String
    var stateRawValue: String
    var startDate: Date
    var lifecycleRevision: Int
    var progressProjectionRevision: Int = 0
    var progressProjectionDigest: Data = Data()
    var createdAt: Date

    init(
      id: UUID,
      itemID: UUID,
      modeRawValue: String,
      stateRawValue: String,
      startDate: Date,
      lifecycleRevision: Int,
      progressProjectionRevision: Int = ProgressProjectionBasis.emptyV1.revision,
      progressProjectionDigest: Data = ProgressProjectionBasis.emptyV1.digest.rawValue,
      createdAt: Date
    ) {
      self.id = id
      self.itemID = itemID
      self.modeRawValue = modeRawValue
      self.stateRawValue = stateRawValue
      self.startDate = startDate
      self.lifecycleRevision = lifecycleRevision
      self.progressProjectionRevision = progressProjectionRevision
      self.progressProjectionDigest = progressProjectionDigest
      self.createdAt = createdAt
    }
  }

  @Model
  final class Operation {
    @Attribute(.unique) var id: UUID
    var envelopeVersion: Int
    var commandKindRawValue: String
    var commandTitle: String?
    var commandContentKindRawValue: String?
    var commandItemID: UUID?
    var commandSessionID: UUID?
    var commandBaseRevision: Int?
    var commandProgressRevision: Int?
    var commandProgressDigest: Data?
    var commandEffectiveAt: Date?
    var commandModeRawValue: String?
    var commandOccurredAt: Date?
    var commandSourceRawValue: String?
    var outcomeKindRawValue: String
    var failureKindRawValue: String?
    var failureItemID: UUID?
    var failureExpectedRevision: Int?
    var failureActualRevision: Int?
    var failureExpectedProgressDigest: Data?
    var failureActualProgressDigest: Data?
    var failureActualStateRawValue: String?
    var failureRequestedStateRawValue: String?
    var failureSessionID: UUID?
    var receiptItemID: UUID?
    var receiptSessionID: UUID?
    var receiptLogEventID: UUID?
    var receiptCommittedAt: Date
    var receiptItemTitle: String?
    var receiptItemSubtitle: String?
    var receiptItemDetail: String?
    var receiptItemKindRawValue: String?
    var receiptItemProgressFraction: Double?
    var receiptItemAssetName: String?
    var receiptItemTrackingRevision: Int?
    var receiptSessionModeRawValue: String?
    var receiptSessionStateRawValue: String?
    var receiptSessionStartDate: Date?
    var receiptSessionLifecycleRevision: Int?
    var receiptSessionProgressRevision: Int?
    var receiptSessionProgressDigest: Data?

    init(
      id: UUID,
      envelopeVersion: Int = 1,
      commandKindRawValue: String,
      commandTitle: String? = nil,
      commandContentKindRawValue: String? = nil,
      commandItemID: UUID? = nil,
      commandSessionID: UUID? = nil,
      commandBaseRevision: Int? = nil,
      commandProgressRevision: Int? = nil,
      commandProgressDigest: Data? = nil,
      commandEffectiveAt: Date? = nil,
      commandModeRawValue: String? = nil,
      commandOccurredAt: Date? = nil,
      commandSourceRawValue: String? = nil,
      outcomeKindRawValue: String,
      failureKindRawValue: String? = nil,
      failureItemID: UUID? = nil,
      failureExpectedRevision: Int? = nil,
      failureActualRevision: Int? = nil,
      failureExpectedProgressDigest: Data? = nil,
      failureActualProgressDigest: Data? = nil,
      failureActualStateRawValue: String? = nil,
      failureRequestedStateRawValue: String? = nil,
      failureSessionID: UUID? = nil,
      receiptItemID: UUID? = nil,
      receiptSessionID: UUID? = nil,
      receiptLogEventID: UUID? = nil,
      receiptCommittedAt: Date,
      receiptItemTitle: String? = nil,
      receiptItemSubtitle: String? = nil,
      receiptItemDetail: String? = nil,
      receiptItemKindRawValue: String? = nil,
      receiptItemProgressFraction: Double? = nil,
      receiptItemAssetName: String? = nil,
      receiptItemTrackingRevision: Int? = nil,
      receiptSessionModeRawValue: String? = nil,
      receiptSessionStateRawValue: String? = nil,
      receiptSessionStartDate: Date? = nil,
      receiptSessionLifecycleRevision: Int? = nil,
      receiptSessionProgressRevision: Int? = nil,
      receiptSessionProgressDigest: Data? = nil
    ) {
      self.id = id
      self.envelopeVersion = envelopeVersion
      self.commandKindRawValue = commandKindRawValue
      self.commandTitle = commandTitle
      self.commandContentKindRawValue = commandContentKindRawValue
      self.commandItemID = commandItemID
      self.commandSessionID = commandSessionID
      self.commandBaseRevision = commandBaseRevision
      self.commandProgressRevision = commandProgressRevision
      self.commandProgressDigest = commandProgressDigest
      self.commandEffectiveAt = commandEffectiveAt
      self.commandModeRawValue = commandModeRawValue
      self.commandOccurredAt = commandOccurredAt
      self.commandSourceRawValue = commandSourceRawValue
      self.outcomeKindRawValue = outcomeKindRawValue
      self.failureKindRawValue = failureKindRawValue
      self.failureItemID = failureItemID
      self.failureExpectedRevision = failureExpectedRevision
      self.failureActualRevision = failureActualRevision
      self.failureExpectedProgressDigest = failureExpectedProgressDigest
      self.failureActualProgressDigest = failureActualProgressDigest
      self.failureActualStateRawValue = failureActualStateRawValue
      self.failureRequestedStateRawValue = failureRequestedStateRawValue
      self.failureSessionID = failureSessionID
      self.receiptItemID = receiptItemID
      self.receiptSessionID = receiptSessionID
      self.receiptLogEventID = receiptLogEventID
      self.receiptCommittedAt = receiptCommittedAt
      self.receiptItemTitle = receiptItemTitle
      self.receiptItemSubtitle = receiptItemSubtitle
      self.receiptItemDetail = receiptItemDetail
      self.receiptItemKindRawValue = receiptItemKindRawValue
      self.receiptItemProgressFraction = receiptItemProgressFraction
      self.receiptItemAssetName = receiptItemAssetName
      self.receiptItemTrackingRevision = receiptItemTrackingRevision
      self.receiptSessionModeRawValue = receiptSessionModeRawValue
      self.receiptSessionStateRawValue = receiptSessionStateRawValue
      self.receiptSessionStartDate = receiptSessionStartDate
      self.receiptSessionLifecycleRevision = receiptSessionLifecycleRevision
      self.receiptSessionProgressRevision = receiptSessionProgressRevision
      self.receiptSessionProgressDigest = receiptSessionProgressDigest
    }
  }

  @Model
  final class SessionLifecycleEvent {
    @Attribute(.unique) var id: UUID
    var sessionID: UUID
    var itemID: UUID
    var kindRawValue: String
    var fromStateRawValue: String?
    var toStateRawValue: String
    var baseLifecycleRevision: Int?
    var resultingLifecycleRevision: Int
    var progressProjectionRevision: Int
    var progressProjectionDigest: Data
    var occurredAt: Date
    var recordedAt: Date
    var sourceRawValue: String

    init(
      id: UUID,
      sessionID: UUID,
      itemID: UUID,
      kindRawValue: String,
      fromStateRawValue: String?,
      toStateRawValue: String,
      baseLifecycleRevision: Int?,
      resultingLifecycleRevision: Int,
      progressProjectionRevision: Int,
      progressProjectionDigest: Data,
      occurredAt: Date,
      recordedAt: Date,
      sourceRawValue: String
    ) {
      self.id = id
      self.sessionID = sessionID
      self.itemID = itemID
      self.kindRawValue = kindRawValue
      self.fromStateRawValue = fromStateRawValue
      self.toStateRawValue = toStateRawValue
      self.baseLifecycleRevision = baseLifecycleRevision
      self.resultingLifecycleRevision = resultingLifecycleRevision
      self.progressProjectionRevision = progressProjectionRevision
      self.progressProjectionDigest = progressProjectionDigest
      self.occurredAt = occurredAt
      self.recordedAt = recordedAt
      self.sourceRawValue = sourceRawValue
    }
  }
}

enum TrackerSchemaV3: VersionedSchema {
  static let versionIdentifier = Schema.Version(3, 0, 0)

  static var models: [any PersistentModel.Type] {
    [
      LibraryItem.self, TrackingSession.self, LogEvent.self, Operation.self,
      SessionLifecycleEvent.self,
    ]
  }

  typealias LibraryItem = TrackerSchemaV2.LibraryItem
  typealias TrackingSession = TrackerSchemaV2.TrackingSession
  typealias SessionLifecycleEvent = TrackerSchemaV2.SessionLifecycleEvent

  @Model
  final class LogEvent {
    @Attribute(.unique) var id: UUID
    var itemID: UUID
    var title: String
    var eventDescription: String
    var kindRawValue: String
    var assetName: String
    var occurrenceKindRawValue: String?
    var occurredAt: Date?
    var localDateYear: Int?
    var localDateMonth: Int?
    var localDateDay: Int?
    var selectedTimeZoneIdentifier: String?
    var sourceRawValue: String?
    var recordedAt: Date

    init(
      id: UUID,
      itemID: UUID,
      title: String,
      eventDescription: String,
      kindRawValue: String,
      assetName: String,
      occurrenceKindRawValue: String?,
      occurredAt: Date? = nil,
      localDateYear: Int? = nil,
      localDateMonth: Int? = nil,
      localDateDay: Int? = nil,
      selectedTimeZoneIdentifier: String? = nil,
      sourceRawValue: String? = nil,
      recordedAt: Date
    ) {
      self.id = id
      self.itemID = itemID
      self.title = title
      self.eventDescription = eventDescription
      self.kindRawValue = kindRawValue
      self.assetName = assetName
      self.occurrenceKindRawValue = occurrenceKindRawValue
      self.occurredAt = occurredAt
      self.localDateYear = localDateYear
      self.localDateMonth = localDateMonth
      self.localDateDay = localDateDay
      self.selectedTimeZoneIdentifier = selectedTimeZoneIdentifier
      self.sourceRawValue = sourceRawValue
      self.recordedAt = recordedAt
    }
  }

  @Model
  final class Operation {
    @Attribute(.unique) var id: UUID
    var envelopeVersion: Int
    var commandKindRawValue: String
    var commandTitle: String?
    var commandContentKindRawValue: String?
    var commandItemID: UUID?
    var commandSessionID: UUID?
    var commandBaseRevision: Int?
    var commandProgressRevision: Int?
    var commandProgressDigest: Data?
    var commandEffectiveAt: Date?
    var commandModeRawValue: String?
    var commandOccurredAt: Date?
    var commandOccurrenceKindRawValue: String?
    var commandLocalDateYear: Int?
    var commandLocalDateMonth: Int?
    var commandLocalDateDay: Int?
    var commandSelectedTimeZoneIdentifier: String?
    var commandSourceRawValue: String?
    var outcomeKindRawValue: String
    var failureKindRawValue: String?
    var failureItemID: UUID?
    var failureExpectedRevision: Int?
    var failureActualRevision: Int?
    var failureExpectedProgressDigest: Data?
    var failureActualProgressDigest: Data?
    var failureActualStateRawValue: String?
    var failureRequestedStateRawValue: String?
    var failureSessionID: UUID?
    var failureLatestAllowedYear: Int?
    var failureLatestAllowedMonth: Int?
    var failureLatestAllowedDay: Int?
    var receiptItemID: UUID?
    var receiptSessionID: UUID?
    var receiptLogEventID: UUID?
    var receiptCommittedAt: Date
    var receiptItemTitle: String?
    var receiptItemSubtitle: String?
    var receiptItemDetail: String?
    var receiptItemKindRawValue: String?
    var receiptItemProgressFraction: Double?
    var receiptItemAssetName: String?
    var receiptItemTrackingRevision: Int?
    var receiptSessionModeRawValue: String?
    var receiptSessionStateRawValue: String?
    var receiptSessionStartDate: Date?
    var receiptSessionLifecycleRevision: Int?
    var receiptSessionProgressRevision: Int?
    var receiptSessionProgressDigest: Data?

    init(
      id: UUID,
      envelopeVersion: Int = 1,
      commandKindRawValue: String,
      commandTitle: String? = nil,
      commandContentKindRawValue: String? = nil,
      commandItemID: UUID? = nil,
      commandSessionID: UUID? = nil,
      commandBaseRevision: Int? = nil,
      commandProgressRevision: Int? = nil,
      commandProgressDigest: Data? = nil,
      commandEffectiveAt: Date? = nil,
      commandModeRawValue: String? = nil,
      commandOccurredAt: Date? = nil,
      commandOccurrenceKindRawValue: String? = nil,
      commandLocalDateYear: Int? = nil,
      commandLocalDateMonth: Int? = nil,
      commandLocalDateDay: Int? = nil,
      commandSelectedTimeZoneIdentifier: String? = nil,
      commandSourceRawValue: String? = nil,
      outcomeKindRawValue: String,
      failureKindRawValue: String? = nil,
      failureItemID: UUID? = nil,
      failureExpectedRevision: Int? = nil,
      failureActualRevision: Int? = nil,
      failureExpectedProgressDigest: Data? = nil,
      failureActualProgressDigest: Data? = nil,
      failureActualStateRawValue: String? = nil,
      failureRequestedStateRawValue: String? = nil,
      failureSessionID: UUID? = nil,
      failureLatestAllowedYear: Int? = nil,
      failureLatestAllowedMonth: Int? = nil,
      failureLatestAllowedDay: Int? = nil,
      receiptItemID: UUID? = nil,
      receiptSessionID: UUID? = nil,
      receiptLogEventID: UUID? = nil,
      receiptCommittedAt: Date,
      receiptItemTitle: String? = nil,
      receiptItemSubtitle: String? = nil,
      receiptItemDetail: String? = nil,
      receiptItemKindRawValue: String? = nil,
      receiptItemProgressFraction: Double? = nil,
      receiptItemAssetName: String? = nil,
      receiptItemTrackingRevision: Int? = nil,
      receiptSessionModeRawValue: String? = nil,
      receiptSessionStateRawValue: String? = nil,
      receiptSessionStartDate: Date? = nil,
      receiptSessionLifecycleRevision: Int? = nil,
      receiptSessionProgressRevision: Int? = nil,
      receiptSessionProgressDigest: Data? = nil
    ) {
      self.id = id
      self.envelopeVersion = envelopeVersion
      self.commandKindRawValue = commandKindRawValue
      self.commandTitle = commandTitle
      self.commandContentKindRawValue = commandContentKindRawValue
      self.commandItemID = commandItemID
      self.commandSessionID = commandSessionID
      self.commandBaseRevision = commandBaseRevision
      self.commandProgressRevision = commandProgressRevision
      self.commandProgressDigest = commandProgressDigest
      self.commandEffectiveAt = commandEffectiveAt
      self.commandModeRawValue = commandModeRawValue
      self.commandOccurredAt = commandOccurredAt
      self.commandOccurrenceKindRawValue = commandOccurrenceKindRawValue
      self.commandLocalDateYear = commandLocalDateYear
      self.commandLocalDateMonth = commandLocalDateMonth
      self.commandLocalDateDay = commandLocalDateDay
      self.commandSelectedTimeZoneIdentifier = commandSelectedTimeZoneIdentifier
      self.commandSourceRawValue = commandSourceRawValue
      self.outcomeKindRawValue = outcomeKindRawValue
      self.failureKindRawValue = failureKindRawValue
      self.failureItemID = failureItemID
      self.failureExpectedRevision = failureExpectedRevision
      self.failureActualRevision = failureActualRevision
      self.failureExpectedProgressDigest = failureExpectedProgressDigest
      self.failureActualProgressDigest = failureActualProgressDigest
      self.failureActualStateRawValue = failureActualStateRawValue
      self.failureRequestedStateRawValue = failureRequestedStateRawValue
      self.failureSessionID = failureSessionID
      self.failureLatestAllowedYear = failureLatestAllowedYear
      self.failureLatestAllowedMonth = failureLatestAllowedMonth
      self.failureLatestAllowedDay = failureLatestAllowedDay
      self.receiptItemID = receiptItemID
      self.receiptSessionID = receiptSessionID
      self.receiptLogEventID = receiptLogEventID
      self.receiptCommittedAt = receiptCommittedAt
      self.receiptItemTitle = receiptItemTitle
      self.receiptItemSubtitle = receiptItemSubtitle
      self.receiptItemDetail = receiptItemDetail
      self.receiptItemKindRawValue = receiptItemKindRawValue
      self.receiptItemProgressFraction = receiptItemProgressFraction
      self.receiptItemAssetName = receiptItemAssetName
      self.receiptItemTrackingRevision = receiptItemTrackingRevision
      self.receiptSessionModeRawValue = receiptSessionModeRawValue
      self.receiptSessionStateRawValue = receiptSessionStateRawValue
      self.receiptSessionStartDate = receiptSessionStartDate
      self.receiptSessionLifecycleRevision = receiptSessionLifecycleRevision
      self.receiptSessionProgressRevision = receiptSessionProgressRevision
      self.receiptSessionProgressDigest = receiptSessionProgressDigest
    }
  }
}

enum StoredLogOccurrenceKind: String {
  case instant
  case localDate
}

enum StoredSessionLifecycleKind: String {
  case start
  case pause
  case resume
  case cancel
}

enum TrackerMigrationPlan: SchemaMigrationPlan {
  static var schemas: [any VersionedSchema.Type] {
    [TrackerSchemaV1.self, TrackerSchemaV2.self, TrackerSchemaV3.self]
  }

  static var stages: [MigrationStage] {
    [migrateV1ToV2, migrateV2ToV3]
  }

  private static let migrateV1ToV2 = MigrationStage.custom(
    fromVersion: TrackerSchemaV1.self,
    toVersion: TrackerSchemaV2.self,
    willMigrate: nil,
    didMigrate: { context in
      let sessions = try context.fetch(FetchDescriptor<TrackerSchemaV2.TrackingSession>())
      let items = try context.fetch(FetchDescriptor<TrackerSchemaV2.LibraryItem>())
      let operations = try context.fetch(FetchDescriptor<TrackerSchemaV2.Operation>())
      let itemsByID = try uniqueRows(items, id: \.id)
      let operationsByID = try uniqueRows(operations, id: \.id)
      let emptyBasis = ProgressProjectionBasis.emptyV1

      for session in sessions {
        guard let item = itemsByID[session.itemID],
          let operation = operationsByID[session.id]
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
        try validateLegacyStartPair(
          session: session,
          item: item,
          operation: operation
        )
      }

      for session in sessions {
        session.progressProjectionRevision = emptyBasis.revision
        session.progressProjectionDigest = emptyBasis.digest.rawValue
        context.insert(
          TrackerSchemaV2.SessionLifecycleEvent(
            id: session.id,
            sessionID: session.id,
            itemID: session.itemID,
            kindRawValue: StoredSessionLifecycleKind.start.rawValue,
            fromStateRawValue: nil,
            toStateRawValue: TrackingSessionState.active.rawValue,
            baseLifecycleRevision: nil,
            resultingLifecycleRevision: 0,
            progressProjectionRevision: emptyBasis.revision,
            progressProjectionDigest: emptyBasis.digest.rawValue,
            occurredAt: session.startDate,
            recordedAt: session.createdAt,
            sourceRawValue: TrackerCommandSource.app.rawValue
          )
        )
      }
      try context.save()
    }
  )

  private static let migrateV2ToV3 = MigrationStage.custom(
    fromVersion: TrackerSchemaV2.self,
    toVersion: TrackerSchemaV3.self,
    willMigrate: nil,
    didMigrate: { context in
      let events = try context.fetch(FetchDescriptor<TrackerSchemaV3.LogEvent>())
      let operations = try context.fetch(FetchDescriptor<TrackerSchemaV3.Operation>())

      for event in events {
        guard event.occurrenceKindRawValue == nil,
          let occurredAt = event.occurredAt,
          event.localDateYear == nil,
          event.localDateMonth == nil,
          event.localDateDay == nil,
          event.selectedTimeZoneIdentifier == nil,
          event.sourceRawValue == nil
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
        event.occurrenceKindRawValue = StoredLogOccurrenceKind.instant.rawValue
        event.occurredAt = occurredAt
        event.sourceRawValue = TrackerCommandSource.app.rawValue
      }

      for operation in operations {
        guard operation.commandOccurrenceKindRawValue == nil,
          operation.commandLocalDateYear == nil,
          operation.commandLocalDateMonth == nil,
          operation.commandLocalDateDay == nil,
          operation.commandSelectedTimeZoneIdentifier == nil,
          operation.failureLatestAllowedYear == nil,
          operation.failureLatestAllowedMonth == nil,
          operation.failureLatestAllowedDay == nil
        else {
          throw SwiftDataTrackerStoreError.corruptStore
        }
        if operation.commandKindRawValue == StoredCommandKind.quickLog.rawValue {
          guard operation.commandOccurredAt != nil,
            operation.commandSourceRawValue == nil
          else {
            throw SwiftDataTrackerStoreError.corruptStore
          }
          operation.commandOccurrenceKindRawValue = StoredLogOccurrenceKind.instant.rawValue
          operation.commandSourceRawValue = TrackerCommandSource.app.rawValue
        }
      }
      try context.save()
    }
  )

  private static func uniqueRows<Row>(
    _ rows: [Row],
    id: KeyPath<Row, UUID>
  ) throws -> [UUID: Row] {
    var result: [UUID: Row] = [:]
    for row in rows {
      guard result.updateValue(row, forKey: row[keyPath: id]) == nil else {
        throw SwiftDataTrackerStoreError.corruptStore
      }
    }
    return result
  }

  private static func validateLegacyStartPair(
    session: TrackerSchemaV2.TrackingSession,
    item: TrackerSchemaV2.LibraryItem,
    operation: TrackerSchemaV2.Operation
  ) throws {
    let (expectedItemRevision, revisionOverflowed) =
      (operation.commandBaseRevision ?? -1).addingReportingOverflow(1)
    guard operation.id == session.id,
      operation.envelopeVersion == 1,
      operation.commandKindRawValue == StoredCommandKind.startTracking.rawValue,
      operation.commandTitle == nil,
      operation.commandContentKindRawValue == nil,
      operation.commandItemID == session.itemID,
      operation.commandSessionID == nil,
      let commandBaseRevision = operation.commandBaseRevision,
      commandBaseRevision >= 0,
      !revisionOverflowed,
      operation.commandProgressRevision == nil,
      operation.commandProgressDigest == nil,
      operation.commandEffectiveAt == session.startDate,
      operation.commandModeRawValue == TrackingMode.justEnjoying.rawValue,
      operation.commandOccurredAt == nil,
      operation.commandSourceRawValue == nil,
      operation.outcomeKindRawValue == StoredOutcomeKind.success.rawValue,
      operation.failureKindRawValue == nil,
      operation.failureItemID == nil,
      operation.failureExpectedRevision == nil,
      operation.failureActualRevision == nil,
      operation.failureExpectedProgressDigest == nil,
      operation.failureActualProgressDigest == nil,
      operation.failureActualStateRawValue == nil,
      operation.failureRequestedStateRawValue == nil,
      operation.failureSessionID == nil,
      operation.receiptItemID == session.itemID,
      operation.receiptSessionID == session.id,
      operation.receiptLogEventID == nil,
      operation.receiptCommittedAt == session.createdAt,
      operation.receiptItemTitle == item.title,
      operation.receiptItemSubtitle == "Added locally",
      operation.receiptItemDetail == "Not started",
      operation.receiptItemKindRawValue == item.kindRawValue,
      operation.receiptItemProgressFraction == nil,
      operation.receiptItemAssetName == "captured-\(item.kindRawValue)",
      operation.receiptItemTrackingRevision == expectedItemRevision,
      operation.receiptSessionModeRawValue == nil,
      operation.receiptSessionStateRawValue == nil,
      operation.receiptSessionStartDate == nil,
      operation.receiptSessionLifecycleRevision == nil,
      operation.receiptSessionProgressRevision == nil,
      operation.receiptSessionProgressDigest == nil,
      session.itemID == item.id,
      session.modeRawValue == TrackingMode.justEnjoying.rawValue,
      TrackingSessionState(rawValue: session.stateRawValue) == .active,
      session.lifecycleRevision == 0,
      item.trackingLifecycleRevision == expectedItemRevision,
      item.updatedAt == max(item.createdAt, operation.receiptCommittedAt)
    else {
      throw SwiftDataTrackerStoreError.corruptStore
    }
  }
}

typealias StoredLibraryItem = TrackerSchemaV3.LibraryItem
typealias StoredTrackingSession = TrackerSchemaV3.TrackingSession
typealias StoredLogEvent = TrackerSchemaV3.LogEvent
typealias StoredOperation = TrackerSchemaV3.Operation
typealias StoredSessionLifecycleEvent = TrackerSchemaV3.SessionLifecycleEvent
