import CoreData
import DownTimedApplication
import DownTimedDomain
import Foundation
import Testing

@testable import DownTimedCoreDataStore

@Suite(.serialized)
struct CoreDataCandidateSnapshotTests {
  @Test func candidateSnapshotDigestIsStableAcrossInsertionOrderPageSizeAndReopen()
    async throws
  {
    let forward = try CandidateSnapshotFixture(name: "forward")
    let reversed = try CandidateSnapshotFixture(name: "reversed")
    defer {
      forward.remove()
      reversed.remove()
    }
    let first = CandidateWorkflowSeed.first
    let second = CandidateWorkflowSeed.second
    try await forward.seed(workflows: [first, second])
    try reversed.copyAllRows(from: forward, reversingRows: true)

    let pageAudit = CandidateSnapshotPageAudit()
    let forwardSnapshot = try forward.read(
      pageSize: 1,
      pageDidRead: pageAudit.record
    )
    let reversedSnapshot = try reversed.read(pageSize: 3)
    let reopenedSnapshot = try forward.read(pageSize: 7)

    #expect(forwardSnapshot == reversedSnapshot)
    #expect(forwardSnapshot == reopenedSnapshot)
    #expect(
      forwardSnapshot.namespace
        == "app.bizarre.downtimed.core-data-candidate-snapshot.v1"
    )
    #expect(forwardSnapshot.modelIdentity == "DownTimedTrackerV2")
    #expect(
      forwardSnapshot.modelChecksum
        == "bOxHwwaWlkJyNn7isyZ5wJ9XuH7H24Mv9yjAU6J8u5U="
    )
    #expect(
      forwardSnapshot.entityCountsByName == [
        "LibraryItem": 2,
        "TrackingSession": 2,
        "LogEvent": 2,
        "TrackerOperation": 6,
        "SessionLifecycleEvent": 2,
      ]
    )
    #expect(forwardSnapshot.digest.count == 32)
    #expect(pageAudit.pages.allSatisfy { $0.rowCount > 0 && $0.rowCount <= 1 })
  }

  @Test func rawOperationPayloadAndOutcomeBytesAffectCandidateSnapshotDigest()
    async throws
  {
    let fixture = try CandidateSnapshotFixture(name: "raw-payloads")
    defer { fixture.remove() }
    try await fixture.seed(workflows: [.first])

    let baseline = try fixture.read(pageSize: 2)
    try fixture.appendByte(
      0xA5,
      to: "commandPayload",
      operationID: CandidateWorkflowSeed.first.captureID.rawValue
    )
    let commandChanged = try fixture.read(pageSize: 2)
    try fixture.appendByte(
      0x5A,
      to: "outcomePayload",
      operationID: CandidateWorkflowSeed.first.captureID.rawValue
    )
    let outcomeChanged = try fixture.read(pageSize: 2)

    #expect(commandChanged.entityCountsByName == baseline.entityCountsByName)
    #expect(outcomeChanged.entityCountsByName == baseline.entityCountsByName)
    #expect(commandChanged.digest != baseline.digest)
    #expect(outcomeChanged.digest != commandChanged.digest)
  }

  @Test func malformedAndUnsupportedRowsFailWithTypedErrors() throws {
    let row = validLibraryItemDiagnosticRow()
    row.removeObject(forKey: "title")
    #expect(
      throws: CoreDataCandidateSnapshotError.malformedRow(
        entityName: "LibraryItem",
        attributeName: "title",
        reason: .missingRequiredValue
      )
    ) {
      try CoreDataCandidateSnapshotReader.encodeDiagnosticRow(
        entityName: "LibraryItem",
        values: row
      )
    }

    row["title"] = "Supported"
    row["progressFraction"] = "not-a-double"
    #expect(
      throws: CoreDataCandidateSnapshotError.unsupportedRowValue(
        entityName: "LibraryItem",
        attributeName: "progressFraction",
        expected: .double
      )
    ) {
      try CoreDataCandidateSnapshotReader.encodeDiagnosticRow(
        entityName: "LibraryItem",
        values: row
      )
    }
  }

  @Test func candidateSnapshotFenceNeverStraddlesAConcurrentStartTransaction()
    async throws
  {
    let fixture = try CandidateSnapshotFixture(name: "transaction-fence")
    defer { fixture.remove() }
    let capture = CandidateWorkflowSeed.first.captureCommand
    let itemID = try await fixture.captureOnly(capture)
    let before = try fixture.read(pageSize: 1)

    let active = try fixture.openActive(readOnly: true)
    let pinned = try active.stack.makePinnedSnapshot()
    let barrier = CandidateSnapshotReadBarrier()
    let reader = try CoreDataCandidateSnapshotReader(
      pageSize: 1,
      pageDidRead: barrier.observe
    )
    let readTask = Task.detached {
      try reader.read(snapshot: pinned)
    }

    guard await candidateSnapshotSignalArrives(barrier.firstLibraryPageRead) else {
      barrier.allowReader.signal()
      _ = try? await readTask.value
      try? pinned.close()
      try? active.stack.close()
      Issue.record("The candidate snapshot did not reach its first bounded page.")
      return
    }

    let writer = try CoreDataTrackerStore.open(
      storeURL: fixture.storeURL,
      now: { CandidateWorkflowSeed.committedAt },
      timeZone: CandidateWorkflowSeed.timeZone
    )
    do {
      _ = try await writer.startTracking(
        StartTrackingCommand(
          id: CandidateWorkflowSeed.first.startID,
          itemID: itemID,
          itemTrackingLifecycleBaseRevision: 0,
          effectiveAt: CandidateWorkflowSeed.first.effectiveAt
        )
      )
      try await writer.close()
    } catch {
      try? await writer.close()
      barrier.allowReader.signal()
      _ = try? await readTask.value
      try? pinned.close()
      try? active.stack.close()
      throw error
    }

    barrier.allowReader.signal()
    let fenced = try await readTask.value
    try pinned.close()
    try active.stack.close()
    let after = try fixture.read(pageSize: 1)

    #expect(fenced == before)
    #expect(
      before.entityCountsByName == [
        "LibraryItem": 1,
        "TrackingSession": 0,
        "LogEvent": 0,
        "TrackerOperation": 1,
        "SessionLifecycleEvent": 0,
      ]
    )
    #expect(
      after.entityCountsByName == [
        "LibraryItem": 1,
        "TrackingSession": 1,
        "LogEvent": 0,
        "TrackerOperation": 2,
        "SessionLifecycleEvent": 1,
      ]
    )
    #expect(after.digest != before.digest)
  }
}

private enum CandidateSnapshotFixtureError: Error {
  case operationNotFound
  case payloadMissing
  case unsupportedAttributeType(entityName: String, attributeName: String)
  case unsupportedAttributeValue(entityName: String, attributeName: String)
}

private final class CandidateSnapshotFixture: @unchecked Sendable {
  let directory: URL
  let storeURL: URL

  init(name: String) throws {
    directory = FileManager.default.temporaryDirectory.appending(
      path: "DownTimedCandidateSnapshotTests-\(name)-\(UUID().uuidString)",
      directoryHint: .isDirectory
    )
    try FileManager.default.createDirectory(
      at: directory,
      withIntermediateDirectories: true
    )
    storeURL = StoreGeneration(1).storeURL(in: directory)
  }

  func seed(workflows: [CandidateWorkflowSeed]) async throws {
    let store = try CoreDataTrackerStore.open(
      storeURL: storeURL,
      now: { CandidateWorkflowSeed.committedAt },
      timeZone: CandidateWorkflowSeed.timeZone
    )
    do {
      for workflow in workflows {
        let captured = try await store.capture(workflow.captureCommand)
        _ = try await store.startTracking(
          StartTrackingCommand(
            id: workflow.startID,
            itemID: captured.itemID,
            itemTrackingLifecycleBaseRevision: 0,
            effectiveAt: workflow.effectiveAt
          )
        )
        _ = try await store.quickLog(
          QuickLogCommand(
            id: workflow.logID,
            itemID: captured.itemID,
            legacyOccurredAt: workflow.loggedAt,
            source: .app
          )
        )
      }
      try await store.close()
    } catch {
      try? await store.close()
      throw error
    }
    try bindGeneration()
  }

  func captureOnly(_ command: CaptureItemCommand) async throws -> LibraryItemID {
    let store = try CoreDataTrackerStore.open(
      storeURL: storeURL,
      now: { CandidateWorkflowSeed.committedAt },
      timeZone: CandidateWorkflowSeed.timeZone
    )
    do {
      let receipt = try await store.capture(command)
      try await store.close()
      try bindGeneration()
      return receipt.itemID
    } catch {
      try? await store.close()
      throw error
    }
  }

  func read(
    pageSize: Int,
    pageDidRead: @escaping @Sendable (CoreDataCandidateSnapshotPage) -> Void = { _ in }
  ) throws -> CoreDataCandidateSnapshot {
    let active = try openActive(readOnly: true)
    defer { try? active.stack.close() }
    let snapshot = try active.stack.makePinnedSnapshot()
    defer { try? snapshot.close() }
    let reader = try CoreDataCandidateSnapshotReader(
      pageSize: pageSize,
      pageDidRead: pageDidRead
    )
    return try reader.read(snapshot: snapshot)
  }

  func openActive(readOnly: Bool) throws -> CoreDataActiveStore {
    try CoreDataGenerationResolver.openActive(
      directory: directory,
      activeModel: CoreDataTrackerModelAudit.loadCheckedInModel(),
      readOnly: readOnly,
      activeAudit: { _ in }
    )
  }

  func appendByte(
    _ byte: UInt8,
    to attributeName: String,
    operationID: UUID
  ) throws {
    let stack = try CoreDataStoreStack.open(
      model: CoreDataTrackerModelAudit.loadCheckedInModel(),
      url: storeURL,
      readOnly: false
    )
    do {
      try stack.context.performAndWait {
        let request = NSFetchRequest<NSManagedObject>(entityName: "TrackerOperation")
        let operation = try stack.context.fetch(request).first { object in
          (object.value(forKey: "id") as? UUID) == operationID
        }
        guard let operation else { throw CandidateSnapshotFixtureError.operationNotFound }
        guard var payload = operation.value(forKey: attributeName) as? Data else {
          throw CandidateSnapshotFixtureError.payloadMissing
        }
        payload.append(byte)
        operation.setValue(payload, forKey: attributeName)
        try stack.context.save()
      }
      try stack.close()
    } catch {
      try? stack.close()
      throw error
    }
  }

  func copyAllRows(
    from source: CandidateSnapshotFixture,
    reversingRows: Bool
  ) throws {
    let model = try CoreDataTrackerModelAudit.loadCheckedInModel()
    let entitySchemas = try model.entities.compactMap {
      try CandidateSnapshotEntitySchema(entity: $0)
    }
    let sourceStack = try CoreDataStoreStack.open(
      model: model,
      url: source.storeURL,
      readOnly: true
    )
    let destinationStack = try CoreDataStoreStack.open(
      model: model,
      url: storeURL,
      readOnly: false
    )
    do {
      for schema in entitySchemas {
        let fetchedRows = try sourceStack.context.performAndWait {
          let request = NSFetchRequest<NSDictionary>(entityName: schema.entityName)
          request.resultType = .dictionaryResultType
          request.propertiesToFetch = schema.attributeNames
          request.sortDescriptors = [NSSortDescriptor(key: "id", ascending: true)]
          return try sourceStack.context.fetch(request).map { row in
            try CandidateSnapshotCopiedRow(schema: schema, values: row)
          }
        }
        let rows = reversingRows ? Array(fetchedRows.reversed()) : fetchedRows

        destinationStack.context.performAndWait {
          for row in rows {
            let object = NSEntityDescription.insertNewObject(
              forEntityName: schema.entityName,
              into: destinationStack.context
            )
            for value in row.values {
              object.setValue(value.value.managedObjectValue, forKey: value.attributeName)
            }
          }
        }
      }
      try destinationStack.context.performAndWait {
        try destinationStack.context.save()
      }
      try sourceStack.close()
      try destinationStack.close()
      try bindGeneration()
    } catch {
      try? sourceStack.close()
      try? destinationStack.close()
      throw error
    }
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }

  private func bindGeneration() throws {
    try StoreBindingManifestStore(directory: directory).save(
      StoreBindingManifest(
        activeGeneration: StoreGeneration(1),
        recoveryGeneration: nil
      )
    )
  }
}

private struct CandidateSnapshotEntitySchema: Sendable {
  let entityName: String
  let attributes: [CandidateSnapshotAttributeSchema]

  init?(entity: NSEntityDescription) throws {
    guard let entityName = entity.name else { return nil }
    self.entityName = entityName
    attributes = try entity.attributesByName.keys.sorted().map { attributeName in
      guard let attribute = entity.attributesByName[attributeName] else {
        throw CandidateSnapshotFixtureError.unsupportedAttributeType(
          entityName: entityName,
          attributeName: attributeName
        )
      }
      return try CandidateSnapshotAttributeSchema(
        entityName: entityName,
        attribute: attribute
      )
    }
  }

  var attributeNames: [String] {
    attributes.map(\.name)
  }
}

private struct CandidateSnapshotAttributeSchema: Sendable {
  enum ValueKind: Sendable {
    case binary
    case date
    case double
    case integer64
    case string
    case uuid
  }

  let name: String
  let valueKind: ValueKind

  init(entityName: String, attribute: NSAttributeDescription) throws {
    name = attribute.name
    switch attribute.attributeType {
    case .binaryDataAttributeType:
      valueKind = .binary
    case .dateAttributeType:
      valueKind = .date
    case .doubleAttributeType:
      valueKind = .double
    case .integer64AttributeType:
      valueKind = .integer64
    case .stringAttributeType:
      valueKind = .string
    case .UUIDAttributeType:
      valueKind = .uuid
    default:
      throw CandidateSnapshotFixtureError.unsupportedAttributeType(
        entityName: entityName,
        attributeName: attribute.name
      )
    }
  }
}

private struct CandidateSnapshotCopiedRow: Sendable {
  struct Value: Sendable {
    let attributeName: String
    let value: CandidateSnapshotCopiedValue
  }

  let values: [Value]

  init(
    schema: CandidateSnapshotEntitySchema,
    values rawValues: NSDictionary
  ) throws {
    values = try schema.attributes.map { attribute in
      let rawValue = rawValues[attribute.name]
      return try Value(
        attributeName: attribute.name,
        value: CandidateSnapshotCopiedValue(
          entityName: schema.entityName,
          attribute: attribute,
          rawValue: rawValue
        )
      )
    }
  }
}

private enum CandidateSnapshotCopiedValue: Sendable {
  case binary(Data)
  case date(Date)
  case double(Double)
  case integer64(Int64)
  case none
  case string(String)
  case uuid(UUID)

  init(
    entityName: String,
    attribute: CandidateSnapshotAttributeSchema,
    rawValue: Any?
  ) throws {
    if rawValue == nil || rawValue is NSNull {
      self = .none
      return
    }

    switch (attribute.valueKind, rawValue) {
    case (.binary, let value as Data):
      self = .binary(value)
    case (.date, let value as Date):
      self = .date(value)
    case (.double, let value as NSNumber):
      self = .double(value.doubleValue)
    case (.integer64, let value as NSNumber):
      self = .integer64(value.int64Value)
    case (.string, let value as String):
      self = .string(value)
    case (.uuid, let value as UUID):
      self = .uuid(value)
    default:
      throw CandidateSnapshotFixtureError.unsupportedAttributeValue(
        entityName: entityName,
        attributeName: attribute.name
      )
    }
  }

  var managedObjectValue: Any? {
    switch self {
    case .binary(let value):
      value
    case .date(let value):
      value
    case .double(let value):
      value
    case .integer64(let value):
      value
    case .none:
      nil
    case .string(let value):
      value
    case .uuid(let value):
      value
    }
  }
}

private struct CandidateWorkflowSeed: Sendable {
  static let committedAt = Date(timeIntervalSince1970: 1_784_500_000.125)
  static let timeZone = TimeZone(secondsFromGMT: 0)!

  static let first = Self(
    captureID: candidateSnapshotCommandID("000000000E01"),
    startID: candidateSnapshotCommandID("000000000E02"),
    logID: candidateSnapshotCommandID("000000000E03"),
    title: "Signal Through Glass",
    kind: .book,
    effectiveAt: committedAt.addingTimeInterval(-3_600),
    loggedAt: committedAt.addingTimeInterval(-1_800)
  )
  static let second = Self(
    captureID: candidateSnapshotCommandID("000000000E11"),
    startID: candidateSnapshotCommandID("000000000E12"),
    logID: candidateSnapshotCommandID("000000000E13"),
    title: "Northbound Static",
    kind: .movie,
    effectiveAt: committedAt.addingTimeInterval(-7_200),
    loggedAt: committedAt.addingTimeInterval(-900)
  )

  let captureID: CommandID
  let startID: CommandID
  let logID: CommandID
  let title: String
  let kind: ContentKind
  let effectiveAt: Date
  let loggedAt: Date

  var captureCommand: CaptureItemCommand {
    CaptureItemCommand(id: captureID, title: title, kind: kind)
  }
}

private final class CandidateSnapshotPageAudit: @unchecked Sendable {
  private let lock = NSLock()
  private var storedPages: [CoreDataCandidateSnapshotPage] = []

  var pages: [CoreDataCandidateSnapshotPage] {
    lock.withLock { storedPages }
  }

  func record(_ page: CoreDataCandidateSnapshotPage) {
    lock.withLock {
      storedPages.append(page)
    }
  }
}

private final class CandidateSnapshotReadBarrier: @unchecked Sendable {
  let firstLibraryPageRead = DispatchSemaphore(value: 0)
  let allowReader = DispatchSemaphore(value: 0)

  private let lock = NSLock()
  private var didBlock = false

  func observe(_ page: CoreDataCandidateSnapshotPage) {
    let shouldBlock = lock.withLock {
      guard page.entityName == "LibraryItem", !didBlock else { return false }
      didBlock = true
      return true
    }
    guard shouldBlock else { return }
    firstLibraryPageRead.signal()
    allowReader.wait()
  }
}

private func validLibraryItemDiagnosticRow() -> NSMutableDictionary {
  [
    "id": UUID(uuidString: "00000000-0000-0000-0000-00000000E901")!,
    "assetName": "diagnostic",
    "createdAt": CandidateWorkflowSeed.committedAt,
    "detail": "Not started",
    "kindRawValue": ContentKind.book.rawValue,
    "libraryVisibilityRawValue": LibraryVisibility.active.rawValue,
    "progressFraction": NSNull(),
    "subtitle": "Added locally",
    "title": "Diagnostic",
    "trackingLifecycleRevision": Int64(0),
    "updatedAt": CandidateWorkflowSeed.committedAt,
  ] as NSMutableDictionary
}

private func candidateSnapshotCommandID(_ suffix: String) -> CommandID {
  CommandID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!
  )
}

private func candidateSnapshotSignalArrives(_ semaphore: DispatchSemaphore) async -> Bool {
  await Task.detached {
    candidateSnapshotSignalArrivesSynchronously(semaphore)
  }.value
}

private func candidateSnapshotSignalArrivesSynchronously(
  _ semaphore: DispatchSemaphore
) -> Bool {
  semaphore.wait(timeout: .now() + 5) == .success
}
