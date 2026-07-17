import CoreData
import DownTimedApplication
import DownTimedDomain
import Foundation

enum CoreDataTrackerMigrationLineage: String, Sendable {
  /// An executable comparison adapter, not a released `TrackerSchemaV1` lineage.
  case unreleasedCoreDataCandidate
}

enum CoreDataTrackerV1ToV2StartBackfillError: Error, Equatable, Sendable {
  case invalidLegacyStartPair
  case invalidBackfilledLifecycleEvents
}

/// Candidate-only V1-to-V2 preparation. This does not assert parity with the
/// normative released-schema fixture contract described as `TrackerSchemaV1`.
enum CoreDataTrackerV1ToV2StartBackfill {
  static func apply(in context: NSManagedObjectContext) throws {
    let expected = try expectedEvents(in: context)
    let existing = try storedEvents(in: context)
    guard existing.keys.allSatisfy({ expected[$0] == existing[$0] }) else {
      throw CoreDataTrackerV1ToV2StartBackfillError.invalidBackfilledLifecycleEvents
    }

    for event in expected.values.sorted(by: { $0.id.uuidString < $1.id.uuidString })
    where existing[event.id] == nil {
      let object = NSEntityDescription.insertNewObject(
        forEntityName: "SessionLifecycleEvent",
        into: context
      )
      object.setValue(event.id, forKey: "id")
      object.setValue(event.sessionID, forKey: "sessionID")
      object.setValue(event.itemID, forKey: "itemID")
      object.setValue(event.kind, forKey: "kindRawValue")
      object.setValue(event.fromState, forKey: "fromStateRawValue")
      object.setValue(event.toState, forKey: "toStateRawValue")
      object.setValue(
        event.baseLifecycleRevision.map { Int64($0) },
        forKey: "baseLifecycleRevision"
      )
      object.setValue(
        Int64(event.resultingLifecycleRevision),
        forKey: "resultingLifecycleRevision"
      )
      object.setValue(
        Int64(event.progressProjectionRevision),
        forKey: "progressProjectionRevision"
      )
      object.setValue(event.progressProjectionDigest, forKey: "progressProjectionDigest")
      object.setValue(event.occurredAt, forKey: "occurredAt")
      object.setValue(event.recordedAt, forKey: "recordedAt")
      object.setValue(event.source, forKey: "sourceRawValue")
    }
  }

  static func audit(in context: NSManagedObjectContext) throws {
    guard try expectedEvents(in: context) == storedEvents(in: context) else {
      throw CoreDataTrackerV1ToV2StartBackfillError.invalidBackfilledLifecycleEvents
    }
  }

  private static func expectedEvents(
    in context: NSManagedObjectContext
  ) throws -> [UUID: LifecycleEvent] {
    let sessions = try legacySessions(in: context)
    let items = try legacyItems(in: context)
    let request = NSFetchRequest<NSDictionary>(entityName: "TrackerOperation")
    request.resultType = .dictionaryResultType
    request.predicate = NSPredicate(
      format: "kind == %@",
      CoreDataTrackerOperationKind.startTracking.rawValue
    )
    request.propertiesToFetch = [
      "id", "commandPayloadVersion", "commandPayload", "outcomePayloadVersion",
      "outcomePayload", "recordedAt",
    ]
    request.sortDescriptors = [NSSortDescriptor(key: "id", ascending: true)]

    var expected: [UUID: LifecycleEvent] = [:]
    var successfulSessionIDs = Set<UUID>()
    for row in try context.fetch(request) {
      guard let operationID = uuid(row["id"]),
        integer(row["commandPayloadVersion"]) == 1,
        integer(row["outcomePayloadVersion"]) == 1,
        let commandData = row["commandPayload"] as? Data,
        let outcomeData = row["outcomePayload"] as? Data,
        let recordedAt = finiteDate(row["recordedAt"]),
        let command = try? JSONDecoder().decode(
          CoreDataStartCommandPayload.self,
          from: commandData
        ),
        command.itemTrackingLifecycleBaseRevision >= 0,
        command.effectiveAt.timeIntervalSinceReferenceDate.isFinite,
        let outcome = try? JSONDecoder().decode(
          CoreDataStoredOutcome<CoreDataStartSuccessPayload>.self,
          from: outcomeData
        )
      else {
        throw CoreDataTrackerV1ToV2StartBackfillError.invalidLegacyStartPair
      }

      switch outcome {
      case .failure:
        guard sessions[operationID] == nil else {
          throw CoreDataTrackerV1ToV2StartBackfillError.invalidLegacyStartPair
        }

      case .success(let success):
        let (expectedItemRevision, overflow) =
          command.itemTrackingLifecycleBaseRevision.addingReportingOverflow(1)
        guard !overflow,
          expectedItemRevision >= 0,
          success.sessionID.rawValue == operationID,
          success.item.id == command.itemID,
          success.itemTrackingLifecycleRevision == expectedItemRevision,
          success.item.trackingLifecycleRevision == expectedItemRevision,
          success.item.progressFraction?.isFinite != false,
          success.committedAt == recordedAt,
          success.committedAt.timeIntervalSinceReferenceDate.isFinite,
          let session = sessions[operationID],
          session.itemID == command.itemID.rawValue,
          session.mode == command.mode,
          session.startDate == command.effectiveAt,
          session.lifecycleRevision >= 0,
          session.progressBasis == .emptyV1,
          session.createdAt == recordedAt,
          session.updatedAt.timeIntervalSinceReferenceDate.isFinite,
          let itemRevision = items[command.itemID.rawValue],
          itemRevision >= expectedItemRevision,
          successfulSessionIDs.insert(operationID).inserted
        else {
          throw CoreDataTrackerV1ToV2StartBackfillError.invalidLegacyStartPair
        }

        let event = LifecycleEvent(
          id: operationID,
          sessionID: operationID,
          itemID: command.itemID.rawValue,
          kind: "start",
          fromState: nil,
          toState: TrackingSessionState.active.rawValue,
          baseLifecycleRevision: nil,
          resultingLifecycleRevision: 0,
          progressProjectionRevision: ProgressProjectionBasis.emptyV1.revision,
          progressProjectionDigest: ProgressProjectionBasis.emptyV1.digest.rawValue,
          occurredAt: session.startDate,
          recordedAt: recordedAt,
          source: TrackerCommandSource.app.rawValue
        )
        guard expected.updateValue(event, forKey: operationID) == nil else {
          throw CoreDataTrackerV1ToV2StartBackfillError.invalidLegacyStartPair
        }
      }
    }

    guard successfulSessionIDs == Set(sessions.keys) else {
      throw CoreDataTrackerV1ToV2StartBackfillError.invalidLegacyStartPair
    }
    return expected
  }

  private static func legacySessions(
    in context: NSManagedObjectContext
  ) throws -> [UUID: LegacySession] {
    let request = NSFetchRequest<NSDictionary>(entityName: "TrackingSession")
    request.resultType = .dictionaryResultType
    request.propertiesToFetch = [
      "id", "itemID", "modeRawValue", "stateRawValue", "startDate", "lifecycleRevision",
      "progressProjectionRevision", "progressProjectionDigest", "createdAt", "updatedAt",
    ]
    var result: [UUID: LegacySession] = [:]
    for row in try context.fetch(request) {
      guard let id = uuid(row["id"]),
        let itemID = uuid(row["itemID"]),
        let modeRawValue = row["modeRawValue"] as? String,
        let mode = TrackingMode(rawValue: modeRawValue),
        let stateRawValue = row["stateRawValue"] as? String,
        TrackingSessionState(rawValue: stateRawValue) != nil,
        let startDate = finiteDate(row["startDate"]),
        let lifecycleRevision = integer(row["lifecycleRevision"]),
        let progressRevision = integer(row["progressProjectionRevision"]),
        let progressDigest = row["progressProjectionDigest"] as? Data,
        let digest = ProgressProjectionDigest(rawValue: progressDigest),
        progressRevision >= 0,
        let createdAt = finiteDate(row["createdAt"]),
        let updatedAt = finiteDate(row["updatedAt"]),
        result.updateValue(
          LegacySession(
            itemID: itemID,
            mode: mode,
            startDate: startDate,
            lifecycleRevision: lifecycleRevision,
            progressBasis: ProgressProjectionBasis(
              revision: progressRevision,
              digest: digest
            ),
            createdAt: createdAt,
            updatedAt: updatedAt
          ),
          forKey: id
        ) == nil
      else {
        throw CoreDataTrackerV1ToV2StartBackfillError.invalidLegacyStartPair
      }
    }
    return result
  }

  private static func legacyItems(
    in context: NSManagedObjectContext
  ) throws -> [UUID: Int] {
    let request = NSFetchRequest<NSDictionary>(entityName: "LibraryItem")
    request.resultType = .dictionaryResultType
    request.propertiesToFetch = ["id", "trackingLifecycleRevision"]
    var result: [UUID: Int] = [:]
    for row in try context.fetch(request) {
      guard let id = uuid(row["id"]),
        let revision = integer(row["trackingLifecycleRevision"]),
        revision >= 0,
        result.updateValue(revision, forKey: id) == nil
      else {
        throw CoreDataTrackerV1ToV2StartBackfillError.invalidLegacyStartPair
      }
    }
    return result
  }

  private static func storedEvents(
    in context: NSManagedObjectContext
  ) throws -> [UUID: LifecycleEvent] {
    let request = NSFetchRequest<NSDictionary>(entityName: "SessionLifecycleEvent")
    request.resultType = .dictionaryResultType
    request.propertiesToFetch = [
      "id", "sessionID", "itemID", "kindRawValue", "fromStateRawValue",
      "toStateRawValue", "baseLifecycleRevision", "resultingLifecycleRevision",
      "progressProjectionRevision", "progressProjectionDigest", "occurredAt", "recordedAt",
      "sourceRawValue",
    ]
    var result: [UUID: LifecycleEvent] = [:]
    for row in try context.fetch(request) {
      guard let id = uuid(row["id"]),
        let sessionID = uuid(row["sessionID"]),
        let itemID = uuid(row["itemID"]),
        let kind = row["kindRawValue"] as? String,
        let toState = row["toStateRawValue"] as? String,
        let resultingRevision = integer(row["resultingLifecycleRevision"]),
        let progressRevision = integer(row["progressProjectionRevision"]),
        let progressDigest = row["progressProjectionDigest"] as? Data,
        let occurredAt = finiteDate(row["occurredAt"]),
        let recordedAt = finiteDate(row["recordedAt"]),
        let source = row["sourceRawValue"] as? String
      else {
        throw CoreDataTrackerV1ToV2StartBackfillError.invalidBackfilledLifecycleEvents
      }
      let event = LifecycleEvent(
        id: id,
        sessionID: sessionID,
        itemID: itemID,
        kind: kind,
        fromState: row["fromStateRawValue"] as? String,
        toState: toState,
        baseLifecycleRevision: integer(row["baseLifecycleRevision"]),
        resultingLifecycleRevision: resultingRevision,
        progressProjectionRevision: progressRevision,
        progressProjectionDigest: progressDigest,
        occurredAt: occurredAt,
        recordedAt: recordedAt,
        source: source
      )
      guard result.updateValue(event, forKey: id) == nil else {
        throw CoreDataTrackerV1ToV2StartBackfillError.invalidBackfilledLifecycleEvents
      }
    }
    return result
  }

  private static func uuid(_ value: Any?) -> UUID? {
    if let value = value as? UUID { return value }
    if let value = value as? NSUUID { return value as UUID }
    return nil
  }

  private static func integer(_ value: Any?) -> Int? {
    guard let number = value as? NSNumber else { return nil }
    let integer = number.int64Value
    guard number.decimalValue == Decimal(integer) else { return nil }
    return Int(exactly: integer)
  }

  private static func finiteDate(_ value: Any?) -> Date? {
    guard let date = value as? Date,
      date.timeIntervalSinceReferenceDate.isFinite
    else {
      return nil
    }
    return date
  }

  private struct LegacySession {
    let itemID: UUID
    let mode: TrackingMode
    let startDate: Date
    let lifecycleRevision: Int
    let progressBasis: ProgressProjectionBasis
    let createdAt: Date
    let updatedAt: Date
  }

  private struct LifecycleEvent: Equatable {
    let id: UUID
    let sessionID: UUID
    let itemID: UUID
    let kind: String
    let fromState: String?
    let toState: String
    let baseLifecycleRevision: Int?
    let resultingLifecycleRevision: Int
    let progressProjectionRevision: Int
    let progressProjectionDigest: Data
    let occurredAt: Date
    let recordedAt: Date
    let source: String
  }
}
