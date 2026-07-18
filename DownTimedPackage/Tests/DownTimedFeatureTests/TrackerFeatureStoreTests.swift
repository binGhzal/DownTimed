import DownTimedApplication
import DownTimedDomain
import DownTimedTestSupport
import Foundation
import Testing

@testable import DownTimedFeature

@MainActor
@Test func trackerFeatureStoreLoadsOneCoherentSnapshot() async throws {
  let service = FeatureStoreProbe(base: InMemoryTrackerService(fixture: PreviewFixture.canonical))
  let store = makeFeatureStore(service: service)

  await store.load()

  let snapshot = try #require(store.snapshot)
  #expect(snapshot.library == PreviewFixture.canonical.libraryHome)
  #expect(snapshot.enjoying == PreviewFixture.canonical.enjoying)
  #expect(snapshot.logbook == PreviewFixture.canonical.logbook)
  #expect(store.phase == .ready)
  #expect(store.issue == nil)
}

@MainActor
@Test func fullLoadCannotPublishRootsFromDifferentGenerations() async throws {
  let before = TrackerFeatureSnapshot(fixture: PreviewFixture.canonical)
  let after = TrackerFeatureSnapshot(
    library: LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: []),
    enjoying: EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: []),
    logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: "")
  )
  let service = SplitGenerationTrackerService(before: before, after: after)
  let store = makeFeatureStore(service: service)

  await store.load()

  let loaded = try #require(store.snapshot)
  #expect(loaded == before)
}

@MainActor
@Test func successfulStartRefreshCannotPublishRootsFromDifferentGenerations() async throws {
  let base = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let captureReceipt = try await base.capture(
    CaptureItemCommand(
      id: featureCommandID("000000000901"),
      title: "Coherent Start",
      kind: .book
    )
  )
  let initialRoot = try await base.rootSnapshot()
  let service = PostStartSplitGenerationTrackerService(
    base: base,
    preStartLibrary: initialRoot.library
  )
  let store = makeFeatureStore(service: service)
  await store.load()

  await store.startJustEnjoying(itemID: captureReceipt.itemID)

  let expected = try await base.rootSnapshot()
  #expect(
    store.snapshot
      == TrackerFeatureSnapshot(
        library: expected.library,
        enjoying: expected.enjoying,
        logbook: expected.logbook
      )
  )
  #expect(await service.rootAndIndividualQueryCounts() == [2, 0, 0, 0])
}

@MainActor
@Test func trackerFeatureStoreUsesItsInjectedClockForPresentationDates() {
  let store = makeFeatureStore(
    service: InMemoryTrackerService(fixture: PreviewFixture.canonical)
  )

  #expect(store.presentationDate == PreviewFixture.canonical.referenceDate)
}

@MainActor
@Test func initialLoadCancellationIsSilentAndRetryable() async throws {
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    libraryFailures: [1: .cancelled]
  )
  let store = makeFeatureStore(service: service)

  await store.load()
  #expect(store.phase == .idle)
  #expect(store.issue == nil)

  await store.load()
  #expect(store.phase == .ready)
  #expect(store.snapshot == TrackerFeatureSnapshot(fixture: PreviewFixture.canonical))
}

@MainActor
@Test func cancelledLoadCannotPublishWhenQueriesIgnoreCancellation() async {
  let service = BlockingInitialLoadService(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical))
  let store = makeFeatureStore(service: service)

  let load = Task { await store.load() }
  await service.waitUntilLibraryQueryStarts()
  load.cancel()
  await service.releaseLibraryQuery()
  await load.value

  #expect(store.phase == .idle)
  #expect(store.snapshot == nil)
  #expect(store.issue == nil)
}

@MainActor
@Test func mutationCannotEnterWhileAnExistingSnapshotReloads() async throws {
  let service = BlockingInitialLoadService(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    blockedLibraryCall: 2
  )
  let sequence = FeatureCommandSequence([featureCommandID("000000000B00")])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)

  let reload = Task { await store.load() }
  await service.waitUntilLibraryQueryStarts()
  await store.quickLog(itemID: itemID)

  #expect(await service.quickLogCallCount() == 0)
  #expect(sequence.generatedCount == 0)
  #expect(store.phase == .loading)
  await service.releaseLibraryQuery()
  await reload.value
  #expect(store.phase == .ready)
}

@MainActor
@Test func initialLoadFailureRedactsDiagnosticText() async {
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    libraryFailures: [1: .privateDiagnostic]
  )
  let store = makeFeatureStore(service: service)

  await store.load()

  #expect(store.phase == .failed)
  #expect(store.issue == .loadingFailed)
  #expect(store.issue?.message.contains("database-token-DO-NOT-LEAK") == false)
}

@MainActor
@Test func manualCaptureUsesAStablePayloadRefreshesOnlyLibraryAndRoutesToTheItem()
  async throws
{
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical)
  )
  let commandID = featureCommandID("000000000A01")
  let sequence = FeatureCommandSequence([commandID])
  let store = makeFeatureStore(service: service, sequence: sequence)
  let draft = ManualCaptureDraft(
    title: try #require(ManualCaptureTitle(rawValue: "  The Long Way Home  ")),
    kind: .movie
  )
  await store.load()
  let before = try #require(store.snapshot)

  let itemID = await store.capture(draft)

  let expectedItemID = LibraryItemID(rawValue: commandID.rawValue)
  let command = try #require(await service.recordedCaptureCommands().only)
  let after = try #require(store.snapshot)
  #expect(itemID == expectedItemID)
  #expect(command.id == commandID)
  #expect(command.title == "The Long Way Home")
  #expect(command.kind == .movie)
  #expect(
    after.library.recentlyActive.contains { item in
      item.itemID == expectedItemID && item.title == "The Long Way Home"
    })
  #expect(after.enjoying == before.enjoying)
  #expect(after.logbook == before.logbook)
  #expect(await service.queryCounts() == FeatureQueryCounts(library: 2, enjoying: 1, logbook: 1))
  #expect(store.routeRequest == .item(id: expectedItemID))
  #expect(store.submission == .idle)
  #expect(store.issue == nil)
}

@MainActor
@Test func unknownManualCaptureOutcomeRetriesTheExactCommand() async throws {
  let commandID = featureCommandID("000000000A02")
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    captureResponseUnknownAfterCommitCalls: [1]
  )
  let sequence = FeatureCommandSequence([
    commandID,
    featureCommandID("000000000A03"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  let draft = ManualCaptureDraft(
    title: try #require(ManualCaptureTitle(rawValue: "A Quiet Orbit")),
    kind: .book
  )
  let action = TrackerFeatureAction.capture(draft: draft)
  await store.load()

  let firstResult = await store.capture(draft)

  #expect(firstResult == nil)
  #expect(store.submission == .retryAvailable(action))
  #expect(store.issue == .outcomeUnknown)
  #expect(store.issueAction == action)

  let retriedResult = await store.capture(draft)

  let commands = await service.recordedCaptureCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
  #expect(retriedResult == LibraryItemID(rawValue: commandID.rawValue))
  #expect(store.submission == .idle)
  #expect(store.issue == nil)
}

@MainActor
@Test func unknownManualCaptureOutcomeRestoresTheExactDraftForPresentation() async throws {
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    captureResponseUnknownAfterCommitCalls: [1]
  )
  let store = makeFeatureStore(service: service)
  let draft = ManualCaptureDraft(
    title: try #require(ManualCaptureTitle(rawValue: "A Reopened Orbit")),
    kind: .audiobook
  )
  let action = TrackerFeatureAction.capture(draft: draft)
  await store.load()

  #expect(await store.capture(draft) == nil)

  #expect(store.manualCaptureDraftForPresentation == draft)
  #expect(store.submission == .retryAvailable(action))
  #expect(store.issue == .outcomeUnknown)
  #expect(store.issueAction == action)
  #expect(store.isActionAvailable(action))
}

@MainActor
@Test(arguments: FeatureCaptureReceiptCorruption.allCases)
private func invalidManualCaptureReceiptIsOutcomeUnknownAndRetriesTheExactCommand(
  corruption: FeatureCaptureReceiptCorruption
) async throws {
  let commandID = featureCommandID("000000000A04")
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    captureReceiptCorruptions: [1: corruption]
  )
  let sequence = FeatureCommandSequence([
    commandID,
    featureCommandID("000000000A05"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  let draft = ManualCaptureDraft(
    title: try #require(ManualCaptureTitle(rawValue: "The Receipt Test")),
    kind: .movie
  )
  let action = TrackerFeatureAction.capture(draft: draft)
  await store.load()

  let firstResult = await store.capture(draft)

  #expect(firstResult == nil)
  #expect(store.submission == .retryAvailable(action))
  #expect(store.issue == .outcomeUnknown)
  #expect(store.issueAction == action)

  let retriedResult = await store.capture(draft)

  let commands = await service.recordedCaptureCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
  #expect(retriedResult == LibraryItemID(rawValue: commandID.rawValue))
  #expect(store.submission == .idle)
  #expect(store.issue == nil)
}

@MainActor
@Test func startJustEnjoyingUsesVisibleRevisionAndRefreshesOneCoherentRoot() async throws {
  let base = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let captureReceipt = try await base.capture(
    CaptureItemCommand(
      id: featureCommandID("000000000B01"),
      title: "Idle Before Start",
      kind: .book
    ))
  let service = FeatureStoreProbe(base: base)
  let sequence = FeatureCommandSequence([featureCommandID("000000000B02")])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let logbookBefore = try #require(store.snapshot?.logbook)

  await store.startJustEnjoying(itemID: captureReceipt.itemID)

  let commands = await service.recordedStartCommands()
  let command = try #require(commands.only)
  let snapshot = try #require(store.snapshot)
  let session = try #require(
    snapshot.enjoying.inProgress.first { $0.itemID == captureReceipt.itemID })
  let counts = await service.queryCounts()
  #expect(command.id == featureCommandID("000000000B02"))
  #expect(command.itemID == captureReceipt.itemID)
  #expect(command.itemTrackingLifecycleBaseRevision == 0)
  #expect(command.effectiveAt == PreviewFixture.canonical.referenceDate)
  #expect(command.mode == .justEnjoying)
  #expect(session.mode == .justEnjoying)
  #expect(snapshot.logbook == logbookBefore)
  #expect(counts == FeatureQueryCounts(library: 2, enjoying: 2, logbook: 2))
  #expect(store.submission == .idle)
}

@MainActor
@Test(arguments: FeatureStartReceiptCorruption.allCases)
private func invalidStartReceiptIsOutcomeUnknownAndRetriesTheExactCommand(
  corruption: FeatureStartReceiptCorruption
) async throws {
  let base = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let captureReceipt = try await base.capture(
    CaptureItemCommand(
      id: featureCommandID("000000000B03"),
      title: "Receipt Integrity",
      kind: .book
    ))
  let service = FeatureStoreProbe(
    base: base,
    startReceiptCorruptions: [1: corruption]
  )
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000B04"),
    featureCommandID("000000000B05"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  let action = TrackerFeatureAction.startJustEnjoying(itemID: captureReceipt.itemID)
  await store.load()

  await store.startJustEnjoying(itemID: captureReceipt.itemID)

  #expect(store.submission == .retryAvailable(action))
  #expect(store.issue == .outcomeUnknown)
  #expect(store.issueAction == action)

  await store.startJustEnjoying(itemID: captureReceipt.itemID)

  let commands = await service.recordedStartCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
  #expect(store.submission == .idle)
}

@MainActor
@Test func invalidStartReceiptRetriesAnExactOffProjectionCommand() async throws {
  let baseFixture = PreviewFixture.canonical
  let item = MediaSummary(
    id: LibraryItemID(rawValue: featureCommandID("000000000B06").rawValue),
    title: "Outside the Home Projection",
    subtitle: "Added locally",
    detail: "Not started",
    kind: .album,
    progressFraction: nil,
    assetName: "outside-home-projection"
  )
  let fixture = TrackerFixture(
    referenceDate: baseFixture.referenceDate,
    timeZoneIdentifier: baseFixture.timeZoneIdentifier,
    libraryHome: baseFixture.libraryHome,
    enjoying: baseFixture.enjoying,
    logbook: baseFixture.logbook,
    canonicalLibraryItems: [item]
  )
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: fixture),
    startReceiptCorruptions: [1: .command]
  )
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000B07"),
    featureCommandID("000000000B08"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  let action = TrackerFeatureAction.startJustEnjoying(itemID: item.itemID)
  await store.load()
  await store.loadItemDetail(id: item.itemID)

  await store.startJustEnjoying(itemID: item.itemID)
  #expect(store.submission == .retryAvailable(action))

  await store.startJustEnjoying(itemID: item.itemID)

  let commands = await service.recordedStartCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
  #expect(store.submission == .idle)
  #expect(store.issue == nil)
}

@MainActor
@Test func quickLogUsesOneStablePayloadAndRefreshesOnlyLogbook() async throws {
  let service = FeatureStoreProbe(base: InMemoryTrackerService(fixture: PreviewFixture.canonical))
  let commandID = featureCommandID("000000000B11")
  let sequence = FeatureCommandSequence([commandID])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let before = try #require(store.snapshot)
  let item = try #require(before.library.upNext)

  await store.quickLog(itemID: item.itemID)

  let command = try #require(await service.recordedQuickLogCommands().only)
  let after = try #require(store.snapshot)
  let counts = await service.queryCounts()
  #expect(command.id == commandID)
  #expect(command.itemID == item.itemID)
  #expect(
    command.occurrence
      == .localDate(
        LocalDate(year: 2026, month: 7, day: 13)!,
        selectedIn: TimeZoneID(rawValue: "Asia/Dubai")!
      ))
  #expect(command.source == .app)
  #expect(after.library == before.library)
  #expect(after.enjoying == before.enjoying)
  #expect(
    after.logbook.sections.flatMap(\.entries).contains { $0.id.rawValue == commandID.rawValue })
  #expect(counts == FeatureQueryCounts(library: 1, enjoying: 1, logbook: 2))
}

@MainActor
@Test func logNowCapturesOneInjectedCivilNowPair() async throws {
  let service = FeatureStoreProbe(base: InMemoryTrackerService(fixture: PreviewFixture.canonical))
  let reading = TrackerCivilNow(
    instant: PreviewFixture.canonical.referenceDate,
    timeZone: TimeZoneID(rawValue: "Pacific/Honolulu")!
  )
  let civilNow = FeatureCivilNowProbe(reading: reading)
  let store = makeFeatureStore(service: service, civilNow: { civilNow.read() })
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)

  let saved = await store.quickLog(itemID: itemID)

  let command = try #require(await service.recordedQuickLogCommands().only)
  #expect(saved)
  #expect(civilNow.readCount == 1)
  #expect(
    command.occurrence
      == .localDate(
        LocalDate(year: 2026, month: 7, day: 13)!,
        selectedIn: reading.timeZone
      ))
  #expect(command.source == .app)
}

@MainActor
@Test func openingChooseDateCapturesOneCivilNowReadingForTheWholeEditor() async throws {
  let reading = TrackerCivilNow(
    instant: PreviewFixture.canonical.referenceDate,
    timeZone: TimeZoneID(rawValue: "Asia/Dubai")!
  )
  let civilNow = FeatureCivilNowProbe(reading: reading)
  let store = makeFeatureStore(
    service: FeatureStoreProbe(
      base: InMemoryTrackerService(fixture: PreviewFixture.canonical)
    ),
    civilNow: { civilNow.read() }
  )
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000101")!)

  let context = try #require(store.makeQuickLogEditorContext(itemID: itemID))

  #expect(civilNow.readCount == 1)
  #expect(context.initialDate == reading.instant)
  #expect(context.maximumDate > reading.instant)
  #expect(context.localDate(for: context.maximumDate) == LocalDate(year: 2026, month: 7, day: 13))
  #expect(context.timeZoneID == reading.timeZone)
}

@MainActor
@Test func chooseDateSubmitsTheSelectedCivilDateAndTimeZone() async throws {
  let service = FeatureStoreProbe(base: InMemoryTrackerService(fixture: PreviewFixture.canonical))
  let store = makeFeatureStore(service: service)
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)
  let selected = LocalDate(year: 2026, month: 7, day: 12)!
  let timeZone = TimeZoneID(rawValue: "America/Los_Angeles")!

  let saved = await store.quickLog(
    itemID: itemID,
    occurredOn: selected,
    selectedIn: timeZone
  )

  let command = try #require(await service.recordedQuickLogCommands().only)
  #expect(saved)
  #expect(command.occurrence == .localDate(selected, selectedIn: timeZone))
  #expect(command.source == .app)
}

@MainActor
@Test func futureDateFailureKeepsTheDraftRecoverableAndUsesANewCommandAfterCorrection()
  async throws
{
  let service = FeatureStoreProbe(base: InMemoryTrackerService(fixture: PreviewFixture.canonical))
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000B15"),
    featureCommandID("000000000B16"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)
  let timeZone = TimeZoneID(rawValue: "Asia/Dubai")!
  let future = LocalDate(year: 2026, month: 7, day: 14)!
  let latestAllowed = LocalDate(year: 2026, month: 7, day: 13)!

  let futureSaved = await store.quickLog(
    itemID: itemID,
    occurredOn: future,
    selectedIn: timeZone
  )

  #expect(!futureSaved)
  #expect(store.issue == .futureQuickLogDate(selected: future, latestAllowed: latestAllowed))
  #expect(
    store.issue?.message(locale: Locale(identifier: "en_US"))
      == "7/14/2026 is in the future. Choose 7/13/2026 or earlier."
  )
  #expect(store.submission == .idle)

  let correctedSaved = await store.quickLog(
    itemID: itemID,
    occurredOn: latestAllowed,
    selectedIn: timeZone
  )

  let commands = await service.recordedQuickLogCommands()
  #expect(correctedSaved)
  #expect(commands.count == 2)
  #expect(commands[0].id != commands[1].id)
  #expect(commands[1].occurrence == .localDate(latestAllowed, selectedIn: timeZone))
  #expect(sequence.generatedCount == 2)
}

@Test func futureDateFailureMessageUsesTheRequestedLocaleDateOrder() throws {
  let selected = try #require(LocalDate(year: 2026, month: 7, day: 14))
  let latestAllowed = try #require(LocalDate(year: 2026, month: 7, day: 13))
  let issue = TrackerFeatureIssue.futureQuickLogDate(
    selected: selected,
    latestAllowed: latestAllowed
  )

  #expect(
    issue.message(locale: Locale(identifier: "en_US"))
      == "7/14/2026 is in the future. Choose 7/13/2026 or earlier."
  )
  #expect(
    issue.message(locale: Locale(identifier: "en_GB"))
      == "14/07/2026 is in the future. Choose 13/07/2026 or earlier."
  )
  #expect(
    issue.message(locale: Locale(identifier: "ar_EG"))
      == "\u{2068}١٤\u{200F}/٧\u{200F}/٢٠٢٦\u{2069} is in the future. Choose \u{2068}١٣\u{200F}/٧\u{200F}/٢٠٢٦\u{2069} or earlier."
  )
}

@Test func futureDateFailureMessagePreservesTheCompleteIntMaxYear() throws {
  let selected = try #require(LocalDate(year: Int.max, month: 12, day: 31))
  let latestAllowed = try #require(LocalDate(year: 1, month: 1, day: 2))

  #expect(
    TrackerFeatureIssue.futureQuickLogDate(
      selected: selected,
      latestAllowed: latestAllowed
    ).message(locale: Locale(identifier: "en_US"))
      == "12/31/\(Int.max) is in the future. Choose 1/2/1 or earlier."
  )
}

@Test func futureDateFailureMessageSupportsLocalizedMonthAndEraFields() throws {
  let selected = try #require(LocalDate(year: 2026, month: 7, day: 14))
  let latestAllowed = try #require(LocalDate(year: 2026, month: 7, day: 13))

  #expect(
    TrackerFeatureIssue.futureQuickLogDate(
      selected: selected,
      latestAllowed: latestAllowed
    ).message(locale: Locale(identifier: "ar_SA"))
      == "\u{2068}١٤ يوليو، ٢٠٢٦ م\u{2069} is in the future. Choose \u{2068}١٣ يوليو، ٢٠٢٦ م\u{2069} or earlier."
  )
}

@MainActor
@Test func sideBySideSceneStoresReloadAfterAnotherSceneCommits() async throws {
  let service = FeatureStoreProbe(base: InMemoryTrackerService(fixture: PreviewFixture.canonical))
  let environment = AppEnvironment(tracker: service)
  let commandID = featureCommandID("000000000B12")
  let firstScene = makeFeatureStore(
    service: environment.tracker,
    sequence: FeatureCommandSequence([commandID]),
    invalidations: environment.trackerInvalidations
  )
  let secondScene = makeFeatureStore(
    service: environment.tracker,
    invalidations: environment.trackerInvalidations
  )
  await firstScene.load()
  await secondScene.load()
  let itemID = try #require(firstScene.snapshot?.library.upNext?.itemID)

  await firstScene.quickLog(itemID: itemID)

  try await waitUntil {
    secondScene.snapshot?.logbook.sections.lazy.flatMap(\.entries).contains {
      $0.id.rawValue == commandID.rawValue
    } == true
  }
  #expect(firstScene !== secondScene)
  #expect(secondScene.phase == .ready)
  #expect(secondScene.issue == nil)
  #expect(
    await service.queryCounts()
      == FeatureQueryCounts(library: 3, enjoying: 3, logbook: 4))
}

@MainActor
@Test func outcomeUnknownStillInvalidatesSiblingScenes() async throws {
  let commandIDs = [
    featureCommandID("000000000B13"),
    featureCommandID("000000000B14"),
  ]

  for (index, commandID) in commandIDs.enumerated() {
    let service = FeatureStoreProbe(
      base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
      quickLogResponseUnknownAfterCommitCalls: index == 0 ? [1] : [],
      quickLogCancellationAfterCommitCalls: index == 1 ? [1] : []
    )
    let invalidations = TrackerInvalidationHub()
    let firstScene = makeFeatureStore(
      service: service,
      sequence: FeatureCommandSequence([commandID]),
      invalidations: invalidations
    )
    let secondScene = makeFeatureStore(
      service: service,
      invalidations: invalidations
    )
    await firstScene.load()
    await secondScene.load()
    let itemID = try #require(firstScene.snapshot?.library.upNext?.itemID)

    await firstScene.quickLog(itemID: itemID)

    #expect(firstScene.submission == .retryAvailable(.quickLog(itemID: itemID)))
    try await waitUntil {
      secondScene.snapshot?.logbook.sections.lazy.flatMap(\.entries).contains {
        $0.id.rawValue == commandID.rawValue
      } == true
    }
  }
}

@MainActor
@Test func concurrentFirstLoadsCreateOnlyOneInvalidationSubscription() async {
  let invalidations = TrackerInvalidationHub()
  let store = makeFeatureStore(
    service: FeatureStoreProbe(
      base: InMemoryTrackerService(fixture: PreviewFixture.canonical)
    ),
    invalidations: invalidations
  )

  async let first: Void = store.load()
  async let second: Void = store.load()
  _ = await (first, second)

  #expect(await invalidations.activeSubscriptionCount() == 1)
}

@Test func selfInvalidationCannotDisplaceAQueuedForeignInvalidation() async throws {
  let invalidations = TrackerInvalidationHub()
  let subscriberSourceID = UUID()
  let foreignSourceID = UUID()
  let subscription = await invalidations.subscribe(excluding: subscriberSourceID)

  await invalidations.invalidate(sourceID: foreignSourceID)
  await invalidations.invalidate(sourceID: subscriberSourceID)

  var iterator = subscription.events.makeAsyncIterator()
  let event = await iterator.next()
  #expect(event?.sourceID == foreignSourceID)
  #expect(event?.revision == 1)
}

@MainActor
@Test func concurrentSubmissionDoesNotIssueASecondCommand() async throws {
  let service = BlockingQuickLogService(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical))
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000B21"),
    featureCommandID("000000000B22"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)

  let first = Task { await store.quickLog(itemID: itemID) }
  await service.waitUntilQuickLogStarts()
  await store.quickLog(itemID: itemID)

  #expect(await service.quickLogCallCount() == 1)
  #expect(store.submission == .submitting(.quickLog(itemID: itemID)))
  await service.releaseQuickLog()
  _ = await first.value
  #expect(await service.quickLogCallCount() == 1)
  #expect(sequence.generatedCount == 1)
}

@MainActor
@Test func knownCommitKeepsSubmissionLockedUntilItsRefreshFinishes() async throws {
  let service = BlockingLogbookRefreshService(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical))
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000B23"),
    featureCommandID("000000000B24"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)

  let first = Task { await store.quickLog(itemID: itemID) }
  await service.waitUntilLogbookRefreshStarts()
  await store.quickLog(itemID: itemID)

  #expect(await service.quickLogCallCount() == 1)
  #expect(store.submission == .submitting(.quickLog(itemID: itemID)))
  #expect(sequence.generatedCount == 1)
  await service.releaseLogbookRefresh()
  _ = await first.value
  #expect(store.submission == .idle)
}

@MainActor
@Test func responseUnknownRetryReusesTheExactQuickLogCommand() async throws {
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    quickLogResponseUnknownAfterCommitCalls: [1]
  )
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000B31"),
    featureCommandID("000000000B32"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)

  await store.quickLog(itemID: itemID)
  #expect(store.submission == .retryAvailable(.quickLog(itemID: itemID)))
  #expect(store.issue == .outcomeUnknown)
  #expect(store.issueAction == .quickLog(itemID: itemID))

  await store.quickLog(itemID: itemID)

  let commands = await service.recordedQuickLogCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
  #expect(store.submission == .idle)
  #expect(
    store.snapshot?.logbook.sections.flatMap(\.entries).filter {
      $0.id.rawValue == featureCommandID("000000000B31").rawValue
    }.count == 1)
}

@MainActor
@Test func invalidQuickLogReceiptIsOutcomeUnknownAndRetriesTheExactCommand() async throws {
  let mismatchedEventID = LogEventID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000BFF")!)
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    quickLogReceiptEventIDOverrides: [1: mismatchedEventID]
  )
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000B35"),
    featureCommandID("000000000B36"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)

  let firstSaved = await store.quickLog(itemID: itemID)

  #expect(!firstSaved)
  #expect(store.submission == .retryAvailable(.quickLog(itemID: itemID)))
  #expect(store.issue == .outcomeUnknown)

  let retrySaved = await store.quickLog(itemID: itemID)

  let commands = await service.recordedQuickLogCommands()
  #expect(retrySaved)
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
}

@MainActor
@Test func nonFiniteQuickLogReceiptIsOutcomeUnknownAndRetriesTheExactCommand() async throws {
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    quickLogReceiptCommittedAtOverrides: [
      1: Date(timeIntervalSinceReferenceDate: .infinity)
    ]
  )
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000B3A"),
    featureCommandID("000000000B3B"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)
  let action = TrackerFeatureAction.quickLog(itemID: itemID)

  let firstSaved = await store.quickLog(itemID: itemID)

  #expect(!firstSaved)
  #expect(store.submission == .retryAvailable(action))
  #expect(store.issue == .outcomeUnknown)

  let retrySaved = await store.quickLog(itemID: itemID)

  let commands = await service.recordedQuickLogCommands()
  #expect(retrySaved)
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
  #expect(store.submission == .idle)
}

@MainActor
@Test func quickLogReceiptAlsoRejectsMismatchedCommandEchoAndItemIdentity() async throws {
  let fixture = PreviewFixture.canonical
  let itemID = try #require(fixture.libraryHome.upNext?.itemID)
  let expectedCommandID = featureCommandID("000000000B37")
  let mismatchedCommand = QuickLogCommand(
    id: featureCommandID("000000000B38"),
    itemID: itemID,
    occurredOn: LocalDate(year: 2026, month: 7, day: 13)!,
    selectedIn: TimeZoneID(rawValue: "Asia/Dubai")!,
    source: .app
  )
  let mismatchedItemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000B39")!)
  let scenarios: [FeatureQuickLogReceiptOverrides] = [
    FeatureQuickLogReceiptOverrides(command: mismatchedCommand),
    FeatureQuickLogReceiptOverrides(itemID: mismatchedItemID),
  ]

  for overrides in scenarios {
    let service = FeatureStoreProbe(
      base: InMemoryTrackerService(fixture: fixture),
      quickLogReceiptCommandOverrides: [1: overrides.command].compactMapValues { $0 },
      quickLogReceiptItemIDOverrides: [1: overrides.itemID].compactMapValues { $0 }
    )
    let store = makeFeatureStore(
      service: service,
      sequence: FeatureCommandSequence([expectedCommandID])
    )
    await store.load()

    let saved = await store.quickLog(itemID: itemID)

    #expect(!saved)
    #expect(store.issue == .outcomeUnknown)
    #expect(store.submission == .retryAvailable(.quickLog(itemID: itemID)))
  }
}

@MainActor
@Test func outcomeUnknownEditorIsLockedToTheExactPendingCivilDate() async throws {
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    quickLogResponseUnknownAfterCommitCalls: [1]
  )
  let store = makeFeatureStore(service: service)
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)
  let selected = LocalDate(year: 2026, month: 7, day: 11)!
  let selectedTimeZone = TimeZoneID(rawValue: "America/Los_Angeles")!

  let saved = await store.quickLog(
    itemID: itemID,
    occurredOn: selected,
    selectedIn: selectedTimeZone
  )
  let retryContext = try #require(store.makeQuickLogEditorContext(itemID: itemID))

  #expect(!saved)
  #expect(store.isQuickLogDateSelectionLocked(itemID: itemID))
  #expect(retryContext.timeZoneID == selectedTimeZone)
  #expect(retryContext.localDate(for: retryContext.initialDate) == selected)
}

@MainActor
@Test func itemUnavailableIdentifiesTheAffectedActionUntilReload() async {
  let service = FeatureStoreProbe(base: InMemoryTrackerService(fixture: PreviewFixture.canonical))
  let store = makeFeatureStore(service: service)
  let missingID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000BAD")!)
  await store.load()

  await store.quickLog(itemID: missingID)

  #expect(store.issue == .itemUnavailable)
  #expect(store.issueAction == .quickLog(itemID: missingID))

  await store.load()
  #expect(store.issue == nil)
  #expect(store.issueAction == nil)
}

@MainActor
@Test func pendingExactRetryBlocksEveryReloadOutcomeWithoutLosingRecovery() async throws {
  let reloadFailures: [FeatureProbeFailure?] = [nil, .privateDiagnostic, .cancelled]

  for reloadFailure in reloadFailures {
    let service = FeatureStoreProbe(
      base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
      libraryFailures: reloadFailure.map { [2: $0] } ?? [:],
      quickLogResponseUnknownAfterCommitCalls: [1]
    )
    let store = makeFeatureStore(service: service)
    await store.load()
    let itemID = try #require(store.snapshot?.library.upNext?.itemID)
    let action = TrackerFeatureAction.quickLog(itemID: itemID)
    await store.quickLog(itemID: itemID)

    await store.load()

    #expect(store.phase == .ready)
    #expect(store.submission == .retryAvailable(action))
    #expect(store.issue == .outcomeUnknown)
    #expect(store.issueAction == action)
    #expect(
      await service.queryCounts()
        == FeatureQueryCounts(library: 1, enjoying: 1, logbook: 1))
  }
}

@MainActor
@Test func cancelledCommandRetryReusesTheExactQuickLogCommand() async throws {
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    quickLogCancellationAfterCommitCalls: [1]
  )
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000B33"),
    featureCommandID("000000000B34"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)

  await store.quickLog(itemID: itemID)
  #expect(store.submission == .retryAvailable(.quickLog(itemID: itemID)))

  await store.quickLog(itemID: itemID)

  let commands = await service.recordedQuickLogCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
  #expect(store.submission == .idle)
}

@MainActor
@Test func staleStartClearsPendingIntentAndRefreshesCurrentData() async throws {
  let base = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let captureReceipt = try await base.capture(
    CaptureItemCommand(
      id: featureCommandID("000000000B41"),
      title: "Changed Elsewhere",
      kind: .game
    ))
  let service = FeatureStoreProbe(base: base)
  let sequence = FeatureCommandSequence([featureCommandID("000000000B43")])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  _ = try await base.startTracking(
    StartTrackingCommand(
      id: featureCommandID("000000000B42"),
      itemID: captureReceipt.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: PreviewFixture.canonical.referenceDate
    ))

  await store.startJustEnjoying(itemID: captureReceipt.itemID)

  #expect(store.issue == .staleData)
  #expect(store.submission == .idle)
  #expect(store.item(id: captureReceipt.itemID)?.trackingLifecycleRevision == 1)
  #expect(
    await service.queryCounts()
      == FeatureQueryCounts(library: 2, enjoying: 2, logbook: 2))
}

@MainActor
@Test func failedStaleRefreshBlocksAnotherMutationUntilReloadSucceeds() async throws {
  let base = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let captureReceipt = try await base.capture(
    CaptureItemCommand(
      id: featureCommandID("000000000B44"),
      title: "Needs Reload",
      kind: .album
    ))
  let service = FeatureStoreProbe(
    base: base,
    libraryFailures: [2: .privateDiagnostic]
  )
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000B46"),
    featureCommandID("000000000B47"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  _ = try await base.startTracking(
    StartTrackingCommand(
      id: featureCommandID("000000000B45"),
      itemID: captureReceipt.itemID,
      itemTrackingLifecycleBaseRevision: 0,
      effectiveAt: PreviewFixture.canonical.referenceDate
    ))

  await store.startJustEnjoying(itemID: captureReceipt.itemID)
  #expect(store.issue == .refreshFailed)
  await store.startJustEnjoying(itemID: captureReceipt.itemID)

  #expect(await service.recordedStartCommands().count == 1)
  #expect(sequence.generatedCount == 1)

  await store.load()
  #expect(store.phase == .ready)
  #expect(store.issue == nil)
  await store.startJustEnjoying(itemID: captureReceipt.itemID)
  #expect(await service.recordedStartCommands().count == 2)
}

@MainActor
@Test func activeSessionConflictRequestsThatExistingRoute() async throws {
  let service = FeatureStoreProbe(base: InMemoryTrackerService(fixture: PreviewFixture.canonical))
  let store = makeFeatureStore(service: service)
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)
  let sessionID = try #require(store.snapshot?.enjoying.continueItem?.sessionID)

  await store.startJustEnjoying(itemID: itemID)

  #expect(store.routeRequest == .trackingSession(id: sessionID))
  #expect(store.issue == .alreadyActive)
  #expect(store.submission == .idle)
  #expect(
    await service.queryCounts()
      == FeatureQueryCounts(library: 1, enjoying: 2, logbook: 1))
}

@MainActor
@Test func activeSessionConflictInvalidatesACachedNoSessionItemDetail() async throws {
  let fixture = PreviewFixture.canonical
  let item = try #require(fixture.libraryHome.upNext)
  let session = try #require(fixture.enjoying.continueItem)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: fixture),
    responses: [.value(item)]
  )
  let store = makeFeatureStore(service: service)
  await store.load()
  await store.loadItemDetail(id: item.itemID)
  #expect(store.currentSession(itemID: item.itemID) == nil)

  await store.startJustEnjoying(itemID: item.itemID)

  #expect(store.routeRequest == .trackingSession(id: session.sessionID))
  #expect(store.itemDetailState(id: item.itemID) == .idle)
  #expect(store.currentSession(itemID: item.itemID) == session)
}

@MainActor
@Test func knownCommitWithRefreshFailureIsNotLeftRetryable() async throws {
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    logbookFailures: [2: .privateDiagnostic]
  )
  let sequence = FeatureCommandSequence([featureCommandID("000000000B51")])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let itemID = try #require(store.snapshot?.library.upNext?.itemID)

  await store.quickLog(itemID: itemID)

  #expect(store.issue == .refreshFailed)
  #expect(store.submission == .idle)
  #expect(await service.recordedQuickLogCommands().count == 1)
}

@MainActor
@Test func stableLookupHelpersResolveEveryLoadedRouteIdentity() async throws {
  let store = makeFeatureStore(
    service: FeatureStoreProbe(base: InMemoryTrackerService(fixture: PreviewFixture.canonical)))
  await store.load()
  let fixture = PreviewFixture.canonical
  let item = try #require(fixture.libraryHome.upNext)
  let session = try #require(fixture.enjoying.continueItem)
  let event = try #require(fixture.logbook.sections.first?.entries.first)

  #expect(store.item(id: item.itemID) == item)
  #expect(store.session(id: session.sessionID) == session)
  #expect(store.logEvent(id: event.id) == event)
}

@MainActor
@Test func itemDetailLoadsOutsideTheBoundedProjectionByStableID() async {
  let item = featureDetailItem(title: "Outside Projection", revision: 3)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.value(item)]
  )
  let store = makeFeatureStore(service: service)
  await store.load()

  #expect(store.item(id: item.itemID) == nil)
  await store.loadItemDetail(id: item.itemID)

  #expect(store.itemDetailState(id: item.itemID) == .loaded(item))
  #expect(store.item(id: item.itemID) == item)
  #expect(await service.itemDetailCallCount() == 1)
}

@MainActor
@Test func itemDetailUsesItsAuthoritativeSessionOutsideTheEnjoyingProjection() async {
  let item = featureDetailItem(title: "Outside Enjoying", revision: 3)
  let session = featureDetailSession(item: item)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.value(item)],
    currentSession: session
  )
  let store = makeFeatureStore(service: service)
  await store.load()

  #expect(store.session(id: session.sessionID) == nil)
  await store.loadItemDetail(id: item.itemID)

  #expect(store.itemDetailState(id: item.itemID) == .loaded(item))
  #expect(store.currentSession(itemID: item.itemID) == session)
}

@MainActor
@Test func stableSessionAndLogEventDetailsLoadOutsideBoundedProjections() async {
  let item = featureDetailItem(title: "Stable Route Item", revision: 2)
  let session = featureDetailSession(item: item)
  let logEvent = featureDetailLogEvent(item: item)
  let service = StableRouteDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    sessionResponse: .value(session),
    logEventResponse: .value(logEvent)
  )
  let store = makeFeatureStore(service: service)
  await store.load()

  #expect(store.session(id: session.sessionID) == nil)
  #expect(store.logEvent(id: logEvent.id) == nil)

  await store.loadSessionDetail(id: session.sessionID)
  await store.loadLogEventDetail(id: logEvent.id)

  #expect(store.sessionDetailState(id: session.sessionID) == .loaded(session))
  #expect(store.logEventDetailState(id: logEvent.id) == .loaded(logEvent))
  #expect(store.session(id: session.sessionID) == session)
  #expect(store.logEvent(id: logEvent.id) == logEvent)
}

@MainActor
@Test func quickLogFromAStableSessionUsesItsItemOutsideBoundedProjections() async {
  let item = featureDetailItem(title: "Session Action Item", revision: 2)
  let session = featureDetailSession(item: item)
  let service = StableRouteDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    sessionResponse: .value(session),
    logEventResponse: .value(nil)
  )
  let store = makeFeatureStore(service: service)
  await store.load()
  await store.loadSessionDetail(id: session.sessionID)

  #expect(store.item(id: item.itemID) == item)
  await store.quickLog(itemID: item.itemID)

  #expect(await service.recordedQuickLogCommands().map(\.itemID) == [item.itemID])
  #expect(store.issue == nil)
}

@MainActor
@Test func exactQuickLogRetryDoesNotRequireTheItemToRemainInAProjection() async throws {
  let item = featureDetailItem(title: "Pending Off Projection", revision: 2)
  let session = featureDetailSession(item: item)
  let service = StableRouteDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    sessionResponse: .value(session),
    logEventResponse: .value(nil),
    quickLogResponseUnknownAfterCommitCalls: [1]
  )
  let invalidations = TrackerInvalidationHub()
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000DB3"),
    featureCommandID("000000000DB4"),
  ])
  let store = makeFeatureStore(
    service: service,
    sequence: sequence,
    invalidations: invalidations
  )
  await store.load()
  await store.loadSessionDetail(id: session.sessionID)

  let firstSaved = await store.quickLog(itemID: item.itemID)
  #expect(!firstSaved)
  #expect(store.submission == .retryAvailable(.quickLog(itemID: item.itemID)))

  await invalidations.invalidate(sourceID: UUID())
  try await waitUntil { store.item(id: item.itemID) == nil }

  let retrySaved = await store.quickLog(itemID: item.itemID)

  let commands = await service.recordedQuickLogCommands()
  #expect(retrySaved)
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
}

@MainActor
@Test func mismatchedStableRouteDetailIdentitiesFailClosed() async {
  let item = featureDetailItem(title: "Wrong Route Identity", revision: 1)
  let wrongSession = featureDetailSession(item: item)
  let wrongLogEvent = featureDetailLogEvent(item: item)
  let requestedSessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DB1")!)
  let requestedLogEventID = LogEventID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DC1")!)
  let service = StableRouteDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    sessionResponse: .value(wrongSession),
    logEventResponse: .value(wrongLogEvent)
  )
  let store = makeFeatureStore(service: service)
  await store.load()

  await store.loadSessionDetail(id: requestedSessionID)
  await store.loadLogEventDetail(id: requestedLogEventID)

  #expect(store.sessionDetailState(id: requestedSessionID) == .failed)
  #expect(store.logEventDetailState(id: requestedLogEventID) == .failed)
  #expect(store.session(id: requestedSessionID) == nil)
  #expect(store.logEvent(id: requestedLogEventID) == nil)
  #expect(store.session(id: wrongSession.sessionID) == nil)
  #expect(store.logEvent(id: wrongLogEvent.id) == nil)
}

@MainActor
@Test func stableRouteDetailsDistinguishAbsenceFromRedactedFailure() async {
  let sessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DB2")!)
  let logEventID = LogEventID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DC2")!)
  let service = StableRouteDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    sessionResponse: .value(nil),
    logEventResponse: .failure(.privateDiagnostic)
  )
  let store = makeFeatureStore(service: service)
  await store.load()

  await store.loadSessionDetail(id: sessionID)
  await store.loadLogEventDetail(id: logEventID)

  #expect(store.sessionDetailState(id: sessionID) == .unavailable)
  #expect(store.logEventDetailState(id: logEventID) == .failed)
  #expect(store.logEventDetailState(id: logEventID).message.contains("database-token") == false)
}

@MainActor
@Test func itemDetailDistinguishesAbsenceFromRedactedRetryableFailure() async {
  let missingID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DA1")!)
  let missingService = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.value(nil)]
  )
  let missingStore = makeFeatureStore(service: missingService)
  await missingStore.load()
  await missingStore.loadItemDetail(id: missingID)
  #expect(missingStore.itemDetailState(id: missingID) == .unavailable)

  let item = featureDetailItem(title: "Recovered Detail", revision: 4)
  let failingService = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.failure(.privateDiagnostic), .value(item)]
  )
  let failingStore = makeFeatureStore(service: failingService)
  await failingStore.load()
  await failingStore.loadItemDetail(id: item.itemID)

  #expect(failingStore.itemDetailState(id: item.itemID) == .failed)
  #expect(failingStore.itemDetailState(id: item.itemID).message.contains("database-token") == false)

  await failingStore.loadItemDetail(id: item.itemID, force: true)
  #expect(failingStore.itemDetailState(id: item.itemID) == .loaded(item))
  #expect(await failingService.itemDetailCallCount() == 2)
}

@MainActor
@Test func requestingItemDetailReloadHandsTheRetryToAViewOwnedTask() async {
  let item = featureDetailItem(title: "Retried Detail", revision: 4)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.failure(.privateDiagnostic), .value(item)]
  )
  let store = makeFeatureStore(service: service)
  await store.load()
  await store.loadItemDetail(id: item.itemID)
  let generation = store.routeDetailGeneration
  #expect(store.itemDetailState(id: item.itemID) == .failed)

  store.requestItemDetailReload(id: item.itemID)

  #expect(store.itemDetailState(id: item.itemID) == .idle)
  #expect(store.routeDetailGeneration != generation)
  await store.loadItemDetail(id: item.itemID)
  #expect(store.itemDetailState(id: item.itemID) == .loaded(item))
  #expect(await service.itemDetailCallCount() == 2)
}

@MainActor
@Test func serviceCancelledItemDetailLoadPublishesRetryableFailure() async {
  let item = featureDetailItem(title: "Cancelled Detail", revision: 1)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.failure(.cancelled)]
  )
  let store = makeFeatureStore(service: service)
  await store.load()

  await store.loadItemDetail(id: item.itemID)

  #expect(store.itemDetailState(id: item.itemID) == .failed)
  #expect(store.itemDetailState(id: item.itemID).message.isEmpty == false)
  #expect(await service.itemDetailCallCount() == 1)
}

@MainActor
@Test func cancellingTheOnlyItemDetailWaiterRestoresIdleAfterTheReadFinishes() async throws {
  let item = featureDetailItem(title: "Dismissed Detail", revision: 1)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.value(item)],
    blocksFirstCall: true
  )
  let store = makeFeatureStore(service: service)
  await store.load()

  let load = Task { await store.loadItemDetail(id: item.itemID) }
  await service.waitUntilItemDetailStarts()
  load.cancel()

  do {
    try await waitUntil {
      store.itemDetailState(id: item.itemID) == .idle
    }
  } catch {
    await service.releaseItemDetail()
    await load.value
    throw error
  }

  #expect(store.itemDetailState(id: item.itemID) == .idle)
  #expect(await service.itemDetailCallCount() == 1)
  await service.releaseItemDetail()
  await load.value
}

@MainActor
@Test func cancellationQueuedBehindDetailCompletionCannotPublishTheResult() async throws {
  let item = featureDetailItem(title: "Cancellation Race", revision: 1)
  let responseReady = DispatchSemaphore(value: 0)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.value(item)],
    blocksFirstCall: true,
    returnSignal: responseReady
  )
  let store = makeFeatureStore(service: service)
  await store.load()

  let load = Task { await store.loadItemDetail(id: item.itemID) }
  await service.waitUntilItemDetailStarts()
  let release = Task.detached {
    await service.releaseItemDetail()
  }
  #expect(synchronouslyWaitForSignal(responseReady))
  synchronouslyAllowEnqueuedWorkToSettle()
  load.cancel()

  await release.value
  await load.value
  #expect(store.itemDetailState(id: item.itemID) == .idle)
}

@MainActor
@Test func mismatchedItemDetailIdentityFailsClosed() async {
  let requestedID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DA2")!)
  let wrongItem = featureDetailItem(title: "Wrong Identity", revision: 1)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.value(wrongItem)]
  )
  let store = makeFeatureStore(service: service)
  await store.load()

  await store.loadItemDetail(id: requestedID)

  #expect(store.itemDetailState(id: requestedID) == .failed)
  #expect(store.item(id: requestedID) == nil)
  #expect(store.item(id: wrongItem.itemID) == nil)
}

@MainActor
@Test func itemNotFoundStartInvalidatesAnAuthoritativeCachedDetail() async {
  let item = featureDetailItem(title: "Deleted Elsewhere", revision: 0)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.value(item)]
  )
  let sequence = FeatureCommandSequence([featureCommandID("000000000D21")])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  await store.loadItemDetail(id: item.itemID)
  #expect(store.itemDetailState(id: item.itemID) == .loaded(item))

  await store.startJustEnjoying(itemID: item.itemID)

  #expect(store.issue == .itemUnavailable)
  #expect(store.itemDetailState(id: item.itemID) == .unavailable)
  #expect(store.item(id: item.itemID) == nil)
}

@MainActor
@Test func itemNotFoundQuickLogInvalidatesAnAuthoritativeCachedDetail() async {
  let item = featureDetailItem(title: "Deleted Before Logging", revision: 0)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.value(item)]
  )
  let sequence = FeatureCommandSequence([featureCommandID("000000000D22")])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  await store.loadItemDetail(id: item.itemID)
  #expect(store.itemDetailState(id: item.itemID) == .loaded(item))

  await store.quickLog(itemID: item.itemID)

  #expect(store.issue == .itemUnavailable)
  #expect(store.submission == .idle)
  #expect(store.itemDetailState(id: item.itemID) == .unavailable)
  #expect(store.item(id: item.itemID) == nil)
}

@MainActor
@Test func concurrentItemDetailLoadsShareOneRead() async {
  let item = featureDetailItem(title: "One Read", revision: 2)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.value(item)],
    blocksFirstCall: true
  )
  let store = makeFeatureStore(service: service)
  await store.load()

  let first = Task { await store.loadItemDetail(id: item.itemID) }
  await service.waitUntilItemDetailStarts()
  let second = Task { await store.loadItemDetail(id: item.itemID) }
  await Task.yield()

  #expect(await service.itemDetailCallCount() == 1)
  await service.releaseItemDetail()
  await first.value
  await second.value
  #expect(store.itemDetailState(id: item.itemID) == .loaded(item))
  #expect(await service.itemDetailCallCount() == 1)
}

@MainActor
@Test func cancellingOneSharedItemDetailWaiterPreservesTheOtherWaiter() async {
  let item = featureDetailItem(title: "Shared Read", revision: 2)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.value(item)],
    blocksFirstCall: true
  )
  let store = makeFeatureStore(service: service)
  await store.load()

  let dismissedLoad = Task { await store.loadItemDetail(id: item.itemID) }
  await service.waitUntilItemDetailStarts()
  let retainedLoad = Task { await store.loadItemDetail(id: item.itemID) }
  await Task.yield()

  dismissedLoad.cancel()
  await dismissedLoad.value
  #expect(store.itemDetailState(id: item.itemID) == .loading)
  #expect(await service.itemDetailCallCount() == 1)

  await service.releaseItemDetail()
  await retainedLoad.value
  #expect(store.itemDetailState(id: item.itemID) == .loaded(item))
  #expect(await service.itemDetailCallCount() == 1)
}

@MainActor
@Test func fullInvalidationInvalidatesCachedItemDetailForStableIDReload() async throws {
  let original = featureDetailItem(title: "Original Detail", revision: 1)
  let updated = featureDetailItem(title: "Updated Detail", revision: 2)
  let service = ItemDetailProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    responses: [.value(original), .value(updated)]
  )
  let invalidations = TrackerInvalidationHub()
  let store = makeFeatureStore(service: service, invalidations: invalidations)
  await store.load()
  await store.loadItemDetail(id: original.itemID)
  let generation = store.routeDetailGeneration

  await invalidations.invalidate(sourceID: UUID())
  try await waitUntil {
    store.routeDetailGeneration != generation
  }

  #expect(store.itemDetailState(id: original.itemID) == .idle)
  await store.loadItemDetail(id: original.itemID)
  #expect(store.itemDetailState(id: original.itemID) == .loaded(updated))
  #expect(await service.itemDetailCallCount() == 2)
}

@MainActor
@Test func foreignInvalidationDiscardsCachedDetailsBeforeAProjectionReloadCompletes() async throws {
  let base = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let service = BlockingInitialLoadService(base: base, blockedLibraryCall: 2)
  let invalidations = TrackerInvalidationHub()
  let store = makeFeatureStore(service: service, invalidations: invalidations)
  let item = try #require(PreviewFixture.canonical.libraryHome.upNext)
  await store.load()
  await store.loadItemDetail(id: item.itemID)
  let generation = store.routeDetailGeneration
  #expect(store.itemDetailState(id: item.itemID) == .loaded(item))

  await invalidations.invalidate(sourceID: UUID())
  await service.waitUntilLibraryQueryStarts()

  #expect(store.routeDetailGeneration != generation)
  #expect(store.itemDetailState(id: item.itemID) == .idle)
  await service.releaseLibraryQuery()
}

@Test func sessionLifecycleActionsRetainTheirSessionAndItemScope() {
  let sessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DD1")!)
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DD2")!)

  let pause = TrackerFeatureAction.pauseTracking(sessionID: sessionID, itemID: itemID)
  let resume = TrackerFeatureAction.resumeTracking(sessionID: sessionID, itemID: itemID)

  #expect(pause.itemID == itemID)
  #expect(pause.sessionID == sessionID)
  #expect(resume.itemID == itemID)
  #expect(resume.sessionID == sessionID)
}

@Test func cancelEmptyActionRetainsItsSessionAndItemScope() {
  let sessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DD3")!)
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DD4")!)

  let cancel = TrackerFeatureAction.cancelEmptyTracking(
    sessionID: sessionID,
    itemID: itemID
  )

  #expect(cancel.itemID == itemID)
  #expect(cancel.sessionID == sessionID)
}

@Test func sessionRecoveryScopeMatchesTheExactSessionButKeepsQuickLogItemRelevant() {
  let itemID = LibraryItemID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DE0")!)
  let firstSessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DE1")!)
  let secondSessionID = TrackingSessionID(
    rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DE2")!)
  let scope = TrackerRecoveryScope.session(
    sessionID: firstSessionID,
    itemID: itemID
  )

  #expect(
    scope.includes(
      .pauseTracking(sessionID: firstSessionID, itemID: itemID)))
  #expect(
    !scope.includes(
      .pauseTracking(sessionID: secondSessionID, itemID: itemID)))
  #expect(
    scope.includes(
      .cancelEmptyTracking(sessionID: firstSessionID, itemID: itemID)))
  #expect(
    !scope.includes(
      .cancelEmptyTracking(sessionID: secondSessionID, itemID: itemID)))
  #expect(scope.includes(.quickLog(itemID: itemID)))
}

@Test func sessionLifecycleRevisionOverflowFailsClosed() {
  #expect(TrackerFeatureStore.nextSessionLifecycleRevision(after: 41) == 42)
  #expect(TrackerFeatureStore.nextSessionLifecycleRevision(after: Int.max) == nil)
}

@Test func sessionLifecycleControlsUseNativeCopyOnlyForMutableStates() {
  let pause = TrackerSessionLifecycleControl(state: .active)
  let resume = TrackerSessionLifecycleControl(state: .paused)

  #expect(pause?.title == "Pause Session")
  #expect(pause?.systemImage == "pause")
  #expect(pause?.progressTitle == "Pausing…")
  #expect(resume?.title == "Resume Session")
  #expect(resume?.systemImage == "play")
  #expect(resume?.progressTitle == "Resuming…")

  for state in [
    TrackingSessionState.planned,
    .completed,
    .abandoned,
    .cancelled,
  ] {
    #expect(TrackerSessionLifecycleControl(state: state) == nil)
  }
}

@Test func cancelControlUsesNativeCopyOnlyForEligibleEmptyJustEnjoyingSessions() throws {
  let active = featureDetailSession(
    item: featureDetailItem(title: "Cancelable", revision: 3)
  )
  let paused = active.transitioning(to: .paused, lifecycleRevision: 1)

  for session in [active, paused] {
    let control = try #require(TrackerSessionCancellationControl(session: session))
    #expect(control.title == "Cancel Session")
    #expect(control.systemImage == "xmark.circle")
    #expect(control.progressTitle == "Cancelling…")
    #expect(control.confirmationTitle == "Cancel Session?")
    #expect(
      control.confirmationMessage
        == "The item stays in your Library. This empty session will be marked cancelled and removed from Enjoying."
    )
    #expect(control.dismissTitle == "Keep Session")
  }

  let ineligible = [
    featureSessionCopy(active, mode: .simpleCounter),
    featureSessionCopy(
      active,
      progressBasis: ProgressProjectionBasis(revision: 1, digest: .emptyV1)
    ),
    featureSessionCopy(active, state: .planned),
    featureSessionCopy(active, state: .completed),
    featureSessionCopy(active, state: .abandoned),
    featureSessionCopy(active, state: .cancelled),
  ]
  for session in ineligible {
    #expect(TrackerSessionCancellationControl(session: session) == nil)
  }
}

@MainActor
@Test func pauseTrackingUsesAuthoritativeBasesPatchesDetailsAndRefreshesOnlyEnjoying() async throws
{
  let base = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let service = FeatureStoreProbe(base: base)
  let commandID = featureCommandID("000000000E01")
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([commandID])
  )
  await store.load()
  let before = try #require(store.snapshot)
  let session = try #require(before.enjoying.continueItem)
  await store.loadItemDetail(id: session.itemID)
  await store.loadSessionDetail(id: session.sessionID)

  await store.pauseTracking(sessionID: session.sessionID, itemID: session.itemID)

  let command = try #require(await service.recordedPauseCommands().only)
  let after = try #require(store.snapshot)
  let patched = try #require(store.session(id: session.sessionID))
  #expect(command.id == commandID)
  #expect(command.sessionID == session.sessionID)
  #expect(command.sessionLifecycleBaseRevision == session.lifecycleRevision)
  #expect(command.progressBasis == session.progressBasis)
  #expect(command.occurredAt == PreviewFixture.canonical.referenceDate)
  #expect(command.source == .app)
  #expect(patched.state == .paused)
  #expect(patched.lifecycleRevision == session.lifecycleRevision + 1)
  #expect(store.sessionDetailState(id: session.sessionID) == .loaded(patched))
  #expect(store.currentSession(itemID: session.itemID) == patched)
  #expect(store.itemDetailState(id: session.itemID) == .loaded(patched.media))
  #expect(after.library == before.library)
  #expect(after.logbook == before.logbook)
  #expect(await service.queryCounts() == FeatureQueryCounts(library: 1, enjoying: 2, logbook: 1))
  #expect(store.submission == .idle)
}

@MainActor
@Test func resumeTrackingSupportsAnAuthoritativeSessionOutsideBoundedProjections() async throws {
  let item = featureDetailItem(title: "Outside Enjoying", revision: 2)
  let progressBasis = ProgressProjectionBasis(revision: 7, digest: .emptyV1)
  let pausedSession = TrackingSessionSummary(
    id: TrackingSessionID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E11")!),
    media: item,
    mode: .simpleCounter,
    state: .paused,
    startDate: PreviewFixture.canonical.referenceDate,
    lifecycleRevision: 4,
    progressBasis: progressBasis
  )
  let emptyFixture = TrackerFixture(
    referenceDate: PreviewFixture.canonical.referenceDate,
    timeZoneIdentifier: PreviewFixture.canonical.timeZoneIdentifier,
    libraryHome: LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: []),
    enjoying: EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: []),
    logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: ""),
    canonicalLibraryItems: [item],
    canonicalTrackingSessions: [pausedSession]
  )
  let service = FeatureStoreProbe(base: InMemoryTrackerService(fixture: emptyFixture))
  let commandID = featureCommandID("000000000E12")
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([commandID])
  )
  await store.load()
  await store.loadSessionDetail(id: pausedSession.sessionID)
  #expect(store.snapshot?.enjoying == emptyFixture.enjoying)

  await store.resumeTracking(
    sessionID: pausedSession.sessionID,
    itemID: pausedSession.itemID
  )

  let command = try #require(await service.recordedResumeCommands().only)
  let resumed = try #require(store.session(id: pausedSession.sessionID))
  #expect(command.id == commandID)
  #expect(command.sessionID == pausedSession.sessionID)
  #expect(command.sessionLifecycleBaseRevision == 4)
  #expect(command.progressBasis == progressBasis)
  #expect(command.occurredAt == PreviewFixture.canonical.referenceDate)
  #expect(command.source == .app)
  #expect(resumed.state == .active)
  #expect(resumed.lifecycleRevision == 5)
  #expect(store.sessionDetailState(id: pausedSession.sessionID) == .loaded(resumed))
  #expect(store.snapshot?.enjoying == emptyFixture.enjoying)
  #expect(await service.queryCounts() == FeatureQueryCounts(library: 1, enjoying: 2, logbook: 1))
}

@MainActor
@Test func responseUnknownPauseRetryReusesTheExactCommandAndLocksOtherMutations() async throws {
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    pauseResponseUnknownAfterCommitCalls: [1]
  )
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000E21"),
    featureCommandID("000000000E22"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let session = try #require(store.snapshot?.enjoying.continueItem)
  let pauseAction = TrackerFeatureAction.pauseTracking(
    sessionID: session.sessionID,
    itemID: session.itemID
  )

  await store.pauseTracking(sessionID: session.sessionID, itemID: session.itemID)

  #expect(store.submission == .retryAvailable(pauseAction))
  #expect(store.issue == .outcomeUnknown)
  #expect(store.isActionAvailable(pauseAction))
  #expect(
    !store.isActionAvailable(
      .resumeTracking(sessionID: session.sessionID, itemID: session.itemID)))
  #expect(!store.isActionAvailable(.quickLog(itemID: session.itemID)))
  await store.resumeTracking(sessionID: session.sessionID, itemID: session.itemID)
  #expect(await service.recordedResumeCommands().isEmpty)
  #expect(sequence.generatedCount == 1)

  await store.pauseTracking(sessionID: session.sessionID, itemID: session.itemID)

  let commands = await service.recordedPauseCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
  #expect(store.submission == .idle)
  #expect(store.session(id: session.sessionID)?.state == .paused)
}

@MainActor
@Test func nonFinitePauseReceiptIsOutcomeUnknownAndRetriesTheExactCommand() async throws {
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    pauseReceiptCommittedAtOverrides: [
      1: Date(timeIntervalSinceReferenceDate: .infinity)
    ]
  )
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000E2A"),
    featureCommandID("000000000E2B"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let session = try #require(store.snapshot?.enjoying.continueItem)
  let action = TrackerFeatureAction.pauseTracking(
    sessionID: session.sessionID,
    itemID: session.itemID
  )

  await store.pauseTracking(sessionID: session.sessionID, itemID: session.itemID)

  #expect(store.submission == .retryAvailable(action))
  #expect(store.issue == .outcomeUnknown)

  await store.pauseTracking(sessionID: session.sessionID, itemID: session.itemID)

  let commands = await service.recordedPauseCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
  #expect(store.submission == .idle)
}

@MainActor
@Test func nonFiniteResumeReceiptIsOutcomeUnknownAndRetriesTheExactCommand() async throws {
  let fixture = cancelFeatureFixture(state: .paused)
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: fixture),
    resumeReceiptCommittedAtOverrides: [
      1: Date(timeIntervalSinceReferenceDate: .infinity)
    ]
  )
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000E2C"),
    featureCommandID("000000000E2D"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let session = try #require(store.snapshot?.enjoying.paused.only)
  let action = TrackerFeatureAction.resumeTracking(
    sessionID: session.sessionID,
    itemID: session.itemID
  )

  await store.resumeTracking(sessionID: session.sessionID, itemID: session.itemID)

  #expect(store.submission == .retryAvailable(action))
  #expect(store.issue == .outcomeUnknown)

  await store.resumeTracking(sessionID: session.sessionID, itemID: session.itemID)

  let commands = await service.recordedResumeCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
  #expect(store.submission == .idle)
}

@MainActor
@Test func replayedPauseReceiptCannotOverwriteALaterBoundedResume() async throws {
  let base = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let refreshGate = FeatureResponseGate()
  let service = FeatureStoreProbe(
    base: base,
    enjoyingResponseGate: refreshGate,
    enjoyingResponseGateCalls: [2],
    pauseResponseUnknownAfterCommitCalls: [1]
  )
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000E51")])
  )
  await store.load()
  let original = try #require(store.snapshot?.enjoying.continueItem)

  await store.pauseTracking(sessionID: original.sessionID, itemID: original.itemID)
  let paused = try #require(await base.trackingSessionDetail(id: original.sessionID))
  _ = try await base.resumeTracking(
    ResumeTrackingCommand(
      id: featureCommandID("000000000E52"),
      sessionID: paused.sessionID,
      sessionLifecycleBaseRevision: paused.lifecycleRevision,
      progressBasis: paused.progressBasis,
      occurredAt: PreviewFixture.canonical.referenceDate,
      source: .app
    ))
  let authoritative = try #require(await base.trackingSessionDetail(id: original.sessionID))
  await store.loadSessionDetail(id: original.sessionID)
  await store.loadItemDetail(id: original.itemID)
  #expect(store.sessionDetailState(id: original.sessionID) == .loaded(authoritative))
  #expect(store.currentSession(itemID: original.itemID) == authoritative)

  let retry = Task {
    await store.pauseTracking(sessionID: original.sessionID, itemID: original.itemID)
  }
  await refreshGate.waitUntilBlocked()

  #expect(authoritative.state == .active)
  #expect(authoritative.lifecycleRevision == 2)
  #expect(store.sessionDetailState(id: original.sessionID) == .loaded(authoritative))
  #expect(store.currentSession(itemID: original.itemID) == authoritative)
  await refreshGate.release()
  await retry.value

  #expect(store.sessionDetailState(id: original.sessionID) == .loaded(authoritative))
  #expect(store.currentSession(itemID: original.itemID) == authoritative)
  let projectedSessions = try #require(store.snapshot).enjoying
  #expect(
    ([projectedSessions.continueItem].compactMap { $0 }
      + projectedSessions.inProgress
      + projectedSessions.paused)
      .first { $0.sessionID == original.sessionID } == authoritative
  )
  let commands = await service.recordedPauseCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
}

@MainActor
@Test func replayedResumeReceiptCannotRegressPostInverseOffProjectionCaches() async throws {
  let item = featureDetailItem(title: "Resume Replay Outside Enjoying", revision: 4)
  let active = featureSessionCopy(
    featureDetailSession(item: item),
    lifecycleRevision: 5
  )
  let original = active.transitioning(to: .paused, lifecycleRevision: 6)
  let fixture = TrackerFixture(
    referenceDate: PreviewFixture.canonical.referenceDate,
    timeZoneIdentifier: PreviewFixture.canonical.timeZoneIdentifier,
    libraryHome: LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: []),
    enjoying: EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: []),
    logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: ""),
    canonicalLibraryItems: [item],
    canonicalTrackingSessions: [original]
  )
  let base = InMemoryTrackerService(fixture: fixture)
  let refreshGate = FeatureResponseGate()
  let service = FeatureStoreProbe(
    base: base,
    enjoyingResponseGate: refreshGate,
    enjoyingResponseGateCalls: [2],
    resumeResponseUnknownAfterCommitCalls: [1]
  )
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000E73")])
  )
  await store.load()
  await store.loadSessionDetail(id: original.sessionID)

  await store.resumeTracking(sessionID: original.sessionID, itemID: original.itemID)
  let resumed = try #require(await base.trackingSessionDetail(id: original.sessionID))
  _ = try await base.pauseTracking(
    PauseTrackingCommand(
      id: featureCommandID("000000000E74"),
      sessionID: resumed.sessionID,
      sessionLifecycleBaseRevision: resumed.lifecycleRevision,
      progressBasis: resumed.progressBasis,
      occurredAt: PreviewFixture.canonical.referenceDate,
      source: .app
    ))
  let authoritative = try #require(await base.trackingSessionDetail(id: original.sessionID))
  await store.loadSessionDetail(id: original.sessionID)
  await store.loadItemDetail(id: original.itemID)
  #expect(store.sessionDetailState(id: original.sessionID) == .loaded(authoritative))
  #expect(store.currentSession(itemID: original.itemID) == authoritative)

  let retry = Task {
    await store.resumeTracking(sessionID: original.sessionID, itemID: original.itemID)
  }
  await refreshGate.waitUntilBlocked()

  #expect(authoritative.state == .paused)
  #expect(authoritative.lifecycleRevision == 8)
  #expect(store.snapshot?.enjoying == fixture.enjoying)
  #expect(store.sessionDetailState(id: original.sessionID) == .loaded(authoritative))
  #expect(store.currentSession(itemID: original.itemID) == authoritative)
  await refreshGate.release()
  await retry.value

  #expect(store.snapshot?.enjoying == fixture.enjoying)
  #expect(store.sessionDetailState(id: original.sessionID) == .loaded(authoritative))
  #expect(store.currentSession(itemID: original.itemID) == authoritative)
  let commands = await service.recordedResumeCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
}

@MainActor
@Test func replayedPauseReceiptReReadsAnAuthoritativeOffProjectionSession() async throws {
  let item = featureDetailItem(title: "Replay Outside Enjoying", revision: 3)
  let original = featureSessionCopy(
    featureDetailSession(item: item),
    lifecycleRevision: 6
  )
  let fixture = TrackerFixture(
    referenceDate: PreviewFixture.canonical.referenceDate,
    timeZoneIdentifier: PreviewFixture.canonical.timeZoneIdentifier,
    libraryHome: LibraryHomeSnapshot(upNext: nil, lists: [], recentlyActive: []),
    enjoying: EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: []),
    logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: ""),
    canonicalLibraryItems: [item],
    canonicalTrackingSessions: [original]
  )
  let base = InMemoryTrackerService(fixture: fixture)
  let service = FeatureStoreProbe(
    base: base,
    pauseResponseUnknownAfterCommitCalls: [1]
  )
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000E53")])
  )
  await store.load()
  await store.loadSessionDetail(id: original.sessionID)

  await store.pauseTracking(sessionID: original.sessionID, itemID: original.itemID)
  await store.loadSessionDetail(id: original.sessionID)
  await store.loadItemDetail(id: original.itemID)
  let paused = try #require(await base.trackingSessionDetail(id: original.sessionID))
  _ = try await base.resumeTracking(
    ResumeTrackingCommand(
      id: featureCommandID("000000000E54"),
      sessionID: paused.sessionID,
      sessionLifecycleBaseRevision: paused.lifecycleRevision,
      progressBasis: paused.progressBasis,
      occurredAt: PreviewFixture.canonical.referenceDate,
      source: .app
    ))

  await store.pauseTracking(sessionID: original.sessionID, itemID: original.itemID)

  let authoritative = try #require(await base.trackingSessionDetail(id: original.sessionID))
  #expect(store.snapshot?.enjoying == fixture.enjoying)
  #expect(store.sessionDetailState(id: original.sessionID) == .loaded(authoritative))
  #expect(store.currentSession(itemID: original.itemID) == authoritative)
  #expect(authoritative.state == .active)
  #expect(authoritative.lifecycleRevision == 8)
}

@MainActor
@Test func pauseReceiptRejectsEveryMutationOutsideStateAndLifecycleRevision() async throws {
  let source = try #require(PreviewFixture.canonical.enjoying.continueItem)
  let expected = source.transitioning(
    to: .paused,
    lifecycleRevision: source.lifecycleRevision + 1
  )
  let differentItem = featureDetailItem(title: "Different Item", revision: 9)
  let malformedSessions = [
    featureSessionCopy(
      expected,
      media: featureMediaCopy(expected.media, title: "Mutated Receipt Title")
    ),
    featureSessionCopy(expected, mode: .keepAJournal),
    featureSessionCopy(
      expected,
      startDate: expected.startDate.addingTimeInterval(60)
    ),
    featureSessionCopy(
      expected,
      id: TrackingSessionID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E55")!)
    ),
    featureSessionCopy(expected, media: differentItem),
    featureSessionCopy(
      expected,
      progressBasis: ProgressProjectionBasis(revision: 1, digest: .emptyV1)
    ),
  ]

  for (index, malformed) in malformedSessions.enumerated() {
    let service = FeatureStoreProbe(
      base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
      pauseReceiptSessionOverride: malformed
    )
    let store = makeFeatureStore(
      service: service,
      sequence: FeatureCommandSequence([
        featureCommandID(String(format: "000000000E%02d", 60 + index))
      ])
    )
    await store.load()
    await store.loadSessionDetail(id: source.sessionID)
    let action = TrackerFeatureAction.pauseTracking(
      sessionID: source.sessionID,
      itemID: source.itemID
    )

    await store.pauseTracking(sessionID: source.sessionID, itemID: source.itemID)

    #expect(store.submission == .retryAvailable(action))
    #expect(store.issue == .outcomeUnknown)
    #expect(store.sessionDetailState(id: source.sessionID) == .idle)
  }
}

@MainActor
@Test func replayedResumeReceiptCannotOverwriteALaterBoundedPause() async throws {
  let active = try #require(PreviewFixture.canonical.enjoying.continueItem)
  let original = active.transitioning(
    to: .paused,
    lifecycleRevision: active.lifecycleRevision + 1
  )
  let fixture = TrackerFixture(
    referenceDate: PreviewFixture.canonical.referenceDate,
    timeZoneIdentifier: PreviewFixture.canonical.timeZoneIdentifier,
    libraryHome: LibraryHomeSnapshot(
      upNext: original.media,
      lists: [],
      recentlyActive: [original.media]
    ),
    enjoying: EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: [original]),
    logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: ""),
    canonicalLibraryItems: [original.media],
    canonicalTrackingSessions: [original]
  )
  let base = InMemoryTrackerService(fixture: fixture)
  let service = FeatureStoreProbe(
    base: base,
    resumeResponseUnknownAfterCommitCalls: [1]
  )
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000E70")])
  )
  await store.load()

  await store.resumeTracking(sessionID: original.sessionID, itemID: original.itemID)
  await store.loadSessionDetail(id: original.sessionID)
  await store.loadItemDetail(id: original.itemID)
  let resumed = try #require(await base.trackingSessionDetail(id: original.sessionID))
  _ = try await base.pauseTracking(
    PauseTrackingCommand(
      id: featureCommandID("000000000E71"),
      sessionID: resumed.sessionID,
      sessionLifecycleBaseRevision: resumed.lifecycleRevision,
      progressBasis: resumed.progressBasis,
      occurredAt: PreviewFixture.canonical.referenceDate,
      source: .app
    ))

  await store.resumeTracking(sessionID: original.sessionID, itemID: original.itemID)

  let authoritative = try #require(await base.trackingSessionDetail(id: original.sessionID))
  #expect(authoritative.state == .paused)
  #expect(authoritative.lifecycleRevision == original.lifecycleRevision + 2)
  #expect(store.sessionDetailState(id: original.sessionID) == .loaded(authoritative))
  #expect(store.currentSession(itemID: original.itemID) == authoritative)
  #expect(
    store.snapshot?.enjoying.paused.first { $0.sessionID == original.sessionID } == authoritative)
  let commands = await service.recordedResumeCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
}

@MainActor
@Test func resumeReceiptRejectsEveryMutationOutsideStateAndLifecycleRevision() async throws {
  let active = try #require(PreviewFixture.canonical.enjoying.continueItem)
  let source = active.transitioning(
    to: .paused,
    lifecycleRevision: active.lifecycleRevision + 1
  )
  let expected = source.transitioning(
    to: .active,
    lifecycleRevision: source.lifecycleRevision + 1
  )
  let differentItem = featureDetailItem(title: "Different Resume Item", revision: 10)
  let malformedSessions = [
    featureSessionCopy(
      expected,
      media: featureMediaCopy(expected.media, title: "Mutated Resume Receipt Title")
    ),
    featureSessionCopy(expected, mode: .keepAJournal),
    featureSessionCopy(
      expected,
      startDate: expected.startDate.addingTimeInterval(60)
    ),
    featureSessionCopy(
      expected,
      id: TrackingSessionID(
        rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000E72")!)
    ),
    featureSessionCopy(expected, media: differentItem),
    featureSessionCopy(
      expected,
      progressBasis: ProgressProjectionBasis(revision: 1, digest: .emptyV1)
    ),
  ]

  for (index, malformed) in malformedSessions.enumerated() {
    let fixture = TrackerFixture(
      referenceDate: PreviewFixture.canonical.referenceDate,
      timeZoneIdentifier: PreviewFixture.canonical.timeZoneIdentifier,
      libraryHome: LibraryHomeSnapshot(
        upNext: source.media,
        lists: [],
        recentlyActive: [source.media]
      ),
      enjoying: EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: [source]),
      logbook: LogbookSnapshot(sections: [], monthSummary: "", yearSummary: ""),
      canonicalLibraryItems: [source.media],
      canonicalTrackingSessions: [source]
    )
    let service = FeatureStoreProbe(
      base: InMemoryTrackerService(fixture: fixture),
      resumeReceiptSessionOverride: malformed
    )
    let store = makeFeatureStore(
      service: service,
      sequence: FeatureCommandSequence([
        featureCommandID(String(format: "000000000E%02d", 80 + index))
      ])
    )
    await store.load()
    await store.loadSessionDetail(id: source.sessionID)
    let action = TrackerFeatureAction.resumeTracking(
      sessionID: source.sessionID,
      itemID: source.itemID
    )

    await store.resumeTracking(sessionID: source.sessionID, itemID: source.itemID)

    #expect(store.submission == .retryAvailable(action))
    #expect(store.issue == .outcomeUnknown)
    #expect(store.sessionDetailState(id: source.sessionID) == .idle)
  }
}

@MainActor
@Test func stalePauseRefreshesEnjoyingInvalidatesTheDetailAndKeepsRecoveryScoped() async throws {
  let base = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let service = FeatureStoreProbe(base: base)
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000E32")])
  )
  await store.load()
  let session = try #require(store.snapshot?.enjoying.continueItem)
  await store.loadSessionDetail(id: session.sessionID)
  _ = try await base.pauseTracking(
    PauseTrackingCommand(
      id: featureCommandID("000000000E31"),
      sessionID: session.sessionID,
      sessionLifecycleBaseRevision: session.lifecycleRevision,
      progressBasis: session.progressBasis,
      occurredAt: PreviewFixture.canonical.referenceDate,
      source: .app
    ))

  await store.pauseTracking(sessionID: session.sessionID, itemID: session.itemID)

  let action = TrackerFeatureAction.pauseTracking(
    sessionID: session.sessionID,
    itemID: session.itemID
  )
  #expect(store.issue == .staleData)
  #expect(store.issueAction == action)
  #expect(store.submission == .idle)
  #expect(store.sessionDetailState(id: session.sessionID) == .idle)
  #expect(store.session(id: session.sessionID)?.state == .paused)
  #expect(await service.queryCounts() == FeatureQueryCounts(library: 1, enjoying: 2, logbook: 1))
}

@MainActor
@Test func newerForeignInvalidationCannotBeOverwrittenByADelayedPauseReceipt() async throws {
  let base = InMemoryTrackerService(fixture: PreviewFixture.canonical)
  let responseGate = FeatureResponseGate()
  let service = FeatureStoreProbe(base: base, pauseResponseGate: responseGate)
  let invalidations = TrackerInvalidationHub()
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000E42")]),
    invalidations: invalidations
  )
  await store.load()
  let original = try #require(store.snapshot?.enjoying.continueItem)
  await store.loadSessionDetail(id: original.sessionID)

  let pause = Task {
    await store.pauseTracking(sessionID: original.sessionID, itemID: original.itemID)
  }
  await responseGate.waitUntilBlocked()
  let paused = try #require(await base.trackingSessionDetail(id: original.sessionID))
  _ = try await base.resumeTracking(
    ResumeTrackingCommand(
      id: featureCommandID("000000000E41"),
      sessionID: paused.sessionID,
      sessionLifecycleBaseRevision: paused.lifecycleRevision,
      progressBasis: paused.progressBasis,
      occurredAt: PreviewFixture.canonical.referenceDate,
      source: .app
    ))
  await invalidations.invalidate(sourceID: UUID())
  try await waitUntil {
    store.sessionDetailState(id: original.sessionID) == .idle
  }

  await responseGate.release()
  await pause.value

  #expect(store.sessionDetailState(id: original.sessionID) == .idle)
  #expect(store.session(id: original.sessionID)?.state == .active)
  #expect(store.session(id: original.sessionID)?.lifecycleRevision == 2)
}

@MainActor
@Test func missingSessionFailsClosedAndMarksItsStableDetailUnavailable() async throws {
  let session = try #require(PreviewFixture.canonical.enjoying.continueItem)
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: PreviewFixture.canonical),
    pauseFailuresBeforeCommit: [1: .sessionNotFound(session.sessionID)]
  )
  let store = makeFeatureStore(service: service)
  await store.load()
  await store.loadSessionDetail(id: session.sessionID)

  await store.pauseTracking(sessionID: session.sessionID, itemID: session.itemID)

  #expect(store.issue == .sessionUnavailable)
  #expect(
    store.issueAction
      == .pauseTracking(sessionID: session.sessionID, itemID: session.itemID))
  #expect(store.submission == .idle)
  #expect(store.sessionDetailState(id: session.sessionID) == .unavailable)
  #expect(store.session(id: session.sessionID) == nil)
}

@MainActor
@Test func cancelEmptyTrackingUsesAuthoritativeBasesRetainsHistoryAndRefreshesOnlyEnjoying()
  async throws
{
  let fixture = cancelFeatureFixture()
  let base = InMemoryTrackerService(fixture: fixture)
  let service = FeatureStoreProbe(base: base)
  let commandID = featureCommandID("000000000EA1")
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([commandID])
  )
  await store.load()
  let before = try #require(store.snapshot)
  let session = try #require(before.enjoying.continueItem)
  await store.loadItemDetail(id: session.itemID)
  await store.loadSessionDetail(id: session.sessionID)

  await store.cancelEmptyTracking(
    sessionID: session.sessionID,
    itemID: session.itemID
  )

  let command = try #require(await service.recordedCancelCommands().only)
  let after = try #require(store.snapshot)
  let retained = try #require(store.session(id: session.sessionID))
  #expect(command.id == commandID)
  #expect(command.sessionID == session.sessionID)
  #expect(command.sessionLifecycleBaseRevision == session.lifecycleRevision)
  #expect(command.progressBasis == .emptyV1)
  #expect(command.occurredAt == fixture.referenceDate)
  #expect(command.source == .app)
  #expect(
    retained
      == session.transitioning(
        to: .cancelled,
        lifecycleRevision: session.lifecycleRevision + 1
      )
  )
  #expect(store.sessionDetailState(id: session.sessionID) == .loaded(retained))
  #expect(store.currentSession(itemID: session.itemID) == nil)
  #expect(store.itemDetailState(id: session.itemID) == .loaded(session.media))
  #expect(after.enjoying == EnjoyingSnapshot(continueItem: nil, inProgress: [], paused: []))
  #expect(after.library == before.library)
  #expect(after.logbook == before.logbook)
  #expect(await service.queryCounts() == FeatureQueryCounts(library: 1, enjoying: 2, logbook: 1))
  #expect(store.submission == .idle)
  #expect(store.issue == nil)
}

@MainActor
@Test func replayedCancelKeepsANewerCurrentSessionForTheSameItem() async throws {
  let fixture = cancelFeatureFixture()
  let base = InMemoryTrackerService(fixture: fixture)
  let service = FeatureStoreProbe(
    base: base,
    cancelResponseUnknownAfterCommitCalls: [1]
  )
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000EA2")])
  )
  await store.load()
  let original = try #require(store.snapshot?.enjoying.continueItem)

  await store.cancelEmptyTracking(
    sessionID: original.sessionID,
    itemID: original.itemID
  )
  #expect(
    store.submission
      == .retryAvailable(
        .cancelEmptyTracking(
          sessionID: original.sessionID,
          itemID: original.itemID
        )))

  let startReceipt = try await base.startTracking(
    StartTrackingCommand(
      id: featureCommandID("000000000EA3"),
      itemID: original.itemID,
      itemTrackingLifecycleBaseRevision: original.media.trackingLifecycleRevision,
      effectiveAt: fixture.referenceDate
    ))
  let newerSession = try #require(
    await base.trackingSessionDetail(id: startReceipt.sessionID)
  )
  await store.loadItemDetail(id: original.itemID)
  await store.loadSessionDetail(id: original.sessionID)
  #expect(store.currentSession(itemID: original.itemID) == newerSession)

  await store.cancelEmptyTracking(
    sessionID: original.sessionID,
    itemID: original.itemID
  )

  let retained = try #require(store.session(id: original.sessionID))
  #expect(retained.state == .cancelled)
  #expect(store.currentSession(itemID: original.itemID) == newerSession)
  #expect(store.itemDetailState(id: original.itemID) == .loaded(startReceipt.item))
  #expect(
    store.snapshot?.enjoying.inProgress.first { $0.sessionID == newerSession.sessionID }
      == newerSession
  )
  let commands = await service.recordedCancelCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
}

@MainActor
@Test func missingOldSessionDuringCancelReconciliationKeepsTheNewProjectedCurrentSession()
  async throws
{
  let fixture = cancelFeatureFixture()
  let base = InMemoryTrackerService(fixture: fixture)
  let original = try #require(fixture.enjoying.continueItem)
  let service = FeatureStoreProbe(
    base: base,
    nilSessionDetailIDs: [original.sessionID],
    cancelResponseUnknownAfterCommitCalls: [1]
  )
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000EA4")])
  )
  await store.load()

  await store.cancelEmptyTracking(
    sessionID: original.sessionID,
    itemID: original.itemID
  )
  let startReceipt = try await base.startTracking(
    StartTrackingCommand(
      id: featureCommandID("000000000EA5"),
      itemID: original.itemID,
      itemTrackingLifecycleBaseRevision: original.media.trackingLifecycleRevision,
      effectiveAt: fixture.referenceDate
    ))
  let newerSession = try #require(
    await base.trackingSessionDetail(id: startReceipt.sessionID)
  )
  await store.loadItemDetail(id: original.itemID)
  #expect(store.currentSession(itemID: original.itemID) == newerSession)

  await store.cancelEmptyTracking(
    sessionID: original.sessionID,
    itemID: original.itemID
  )

  #expect(store.sessionDetailState(id: original.sessionID) == .unavailable)
  #expect(store.currentSession(itemID: original.itemID) == newerSession)
  #expect(
    store.snapshot?.enjoying.inProgress.first { $0.sessionID == newerSession.sessionID }
      == newerSession
  )
}

@MainActor
@Test func pausedCancelUsesItsVisibleBasesAndRetainsTheCancelledDirectDetail() async throws {
  let fixture = cancelFeatureFixture(state: .paused)
  let service = FeatureStoreProbe(base: InMemoryTrackerService(fixture: fixture))
  let commandID = featureCommandID("000000000EA6")
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([commandID])
  )
  await store.load()
  let source = try #require(store.snapshot?.enjoying.paused.only)
  await store.loadSessionDetail(id: source.sessionID)

  await store.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )

  let command = try #require(await service.recordedCancelCommands().only)
  #expect(command.id == commandID)
  #expect(command.sessionLifecycleBaseRevision == source.lifecycleRevision)
  #expect(command.progressBasis == source.progressBasis)
  #expect(command.occurredAt == fixture.referenceDate)
  #expect(command.source == .app)
  #expect(
    store.session(id: source.sessionID)
      == source.transitioning(
        to: .cancelled,
        lifecycleRevision: source.lifecycleRevision + 1
      )
  )
  #expect(store.snapshot?.enjoying.paused.isEmpty == true)
  #expect(store.submission == .idle)
}

@MainActor
@Test func responseUnknownCancelRetriesTheExactCommandAndLocksOtherMutations() async throws {
  let fixture = cancelFeatureFixture()
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: fixture),
    cancelResponseUnknownAfterCommitCalls: [1]
  )
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000EA7"),
    featureCommandID("000000000EA8"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let source = try #require(store.snapshot?.enjoying.continueItem)
  let action = TrackerFeatureAction.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )

  await store.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )

  #expect(store.submission == .retryAvailable(action))
  #expect(store.issue == .outcomeUnknown)
  #expect(store.issueAction == action)
  #expect(store.isActionAvailable(action))
  #expect(!store.isActionAvailable(.quickLog(itemID: source.itemID)))
  await store.quickLog(itemID: source.itemID)
  #expect(await service.recordedQuickLogCommands().isEmpty)
  #expect(sequence.generatedCount == 1)

  await store.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )

  let commands = await service.recordedCancelCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
  #expect(store.submission == .idle)
  #expect(store.issue == nil)
  #expect(store.session(id: source.sessionID)?.state == .cancelled)
}

@MainActor
@Test func nonFiniteCancelReceiptIsOutcomeUnknownAndRetriesTheExactCommand() async throws {
  let fixture = cancelFeatureFixture()
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: fixture),
    cancelReceiptCommittedAtOverrides: [
      1: Date(timeIntervalSinceReferenceDate: .infinity)
    ]
  )
  let sequence = FeatureCommandSequence([
    featureCommandID("000000000EB1"),
    featureCommandID("000000000EB2"),
  ])
  let store = makeFeatureStore(service: service, sequence: sequence)
  await store.load()
  let session = try #require(store.snapshot?.enjoying.continueItem)
  let action = TrackerFeatureAction.cancelEmptyTracking(
    sessionID: session.sessionID,
    itemID: session.itemID
  )

  await store.cancelEmptyTracking(
    sessionID: session.sessionID,
    itemID: session.itemID
  )

  #expect(store.submission == .retryAvailable(action))
  #expect(store.issue == .outcomeUnknown)

  await store.cancelEmptyTracking(
    sessionID: session.sessionID,
    itemID: session.itemID
  )

  let commands = await service.recordedCancelCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(sequence.generatedCount == 1)
  #expect(store.submission == .idle)
}

@MainActor
@Test func expectedMissingSessionCancelClearsPendingAndMapsTheAffectedSession() async throws {
  let fixture = cancelFeatureFixture()
  let source = try #require(fixture.enjoying.continueItem)
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: fixture),
    cancelFailuresBeforeCommit: [1: .sessionNotFound(source.sessionID)]
  )
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000EA9")])
  )
  await store.load()
  await store.loadSessionDetail(id: source.sessionID)

  await store.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )

  let action = TrackerFeatureAction.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )
  #expect(store.submission == .idle)
  #expect(store.issue == .sessionUnavailable)
  #expect(store.issueAction == action)
  #expect(store.sessionDetailState(id: source.sessionID) == .unavailable)
  #expect(store.isActionAvailable(.quickLog(itemID: source.itemID)))
}

@MainActor
@Test func ineligibleSessionsNeverSubmitACancelCommand() async throws {
  let fixtures = [
    cancelFeatureFixture(mode: .simpleCounter),
    cancelFeatureFixture(
      progressBasis: ProgressProjectionBasis(revision: 1, digest: .emptyV1)
    ),
    cancelFeatureFixture(state: .completed),
  ]

  for fixture in fixtures {
    let source = try #require(fixture.canonicalTrackingSessions.only)
    let service = FeatureStoreProbe(base: InMemoryTrackerService(fixture: fixture))
    let store = makeFeatureStore(service: service)
    await store.load()
    await store.loadSessionDetail(id: source.sessionID)

    await store.cancelEmptyTracking(
      sessionID: source.sessionID,
      itemID: source.itemID
    )

    #expect(await service.recordedCancelCommands().isEmpty)
    #expect(store.submission == .idle)
    #expect(store.issue == .staleData)
  }
}

@MainActor
@Test func mutatedCancelReceiptFailsClosedThenExactRetryUsesTheOriginalCommand() async throws {
  let fixture = cancelFeatureFixture()
  let source = try #require(fixture.enjoying.continueItem)
  let expected = source.transitioning(
    to: .cancelled,
    lifecycleRevision: source.lifecycleRevision + 1
  )
  let malformed = featureSessionCopy(
    expected,
    media: featureMediaCopy(expected.media, title: "Mutated Cancel Receipt")
  )
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: fixture),
    cancelReceiptSessionOverrides: [1: malformed]
  )
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000EAA")])
  )
  await store.load()
  await store.loadItemDetail(id: source.itemID)
  await store.loadSessionDetail(id: source.sessionID)
  let action = TrackerFeatureAction.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )

  await store.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )

  #expect(store.submission == .retryAvailable(action))
  #expect(store.issue == .outcomeUnknown)
  #expect(store.sessionDetailState(id: source.sessionID) == .idle)
  #expect(store.itemDetailState(id: source.itemID) == .idle)

  await store.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )

  let commands = await service.recordedCancelCommands()
  #expect(commands.count == 2)
  #expect(commands.first == commands.last)
  #expect(store.submission == .idle)
  #expect(store.issue == nil)
  #expect(store.session(id: source.sessionID) == expected)
  #expect(store.currentSession(itemID: source.itemID) == nil)
}

@MainActor
@Test func cancelReceiptRejectsAMismatchedCommandEcho() async throws {
  let fixture = cancelFeatureFixture()
  let source = try #require(fixture.enjoying.continueItem)
  let mismatchedCommand = CancelEmptyTrackingCommand(
    id: featureCommandID("000000000EB0"),
    sessionID: source.sessionID,
    sessionLifecycleBaseRevision: source.lifecycleRevision,
    progressBasis: source.progressBasis,
    occurredAt: fixture.referenceDate,
    source: .app
  )
  let service = FeatureStoreProbe(
    base: InMemoryTrackerService(fixture: fixture),
    cancelReceiptCommandOverrides: [1: mismatchedCommand]
  )
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000EAF")])
  )
  await store.load()
  await store.loadSessionDetail(id: source.sessionID)
  let action = TrackerFeatureAction.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )

  await store.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )

  #expect(store.submission == .retryAvailable(action))
  #expect(store.issue == .outcomeUnknown)
  #expect(store.sessionDetailState(id: source.sessionID) == .idle)
  #expect(await service.recordedCancelCommands().only?.id == featureCommandID("000000000EAF"))
}

@MainActor
@Test func staleCancelRefreshesEnjoyingAndClearsThePendingCommand() async throws {
  let fixture = cancelFeatureFixture()
  let base = InMemoryTrackerService(fixture: fixture)
  let service = FeatureStoreProbe(base: base)
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000EAB")])
  )
  await store.load()
  let source = try #require(store.snapshot?.enjoying.continueItem)
  await store.loadSessionDetail(id: source.sessionID)
  _ = try await base.pauseTracking(
    PauseTrackingCommand(
      id: featureCommandID("000000000EAC"),
      sessionID: source.sessionID,
      sessionLifecycleBaseRevision: source.lifecycleRevision,
      progressBasis: source.progressBasis,
      occurredAt: fixture.referenceDate,
      source: .app
    ))

  await store.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )

  let action = TrackerFeatureAction.cancelEmptyTracking(
    sessionID: source.sessionID,
    itemID: source.itemID
  )
  #expect(store.submission == .idle)
  #expect(store.issue == .staleData)
  #expect(store.issueAction == action)
  #expect(store.sessionDetailState(id: source.sessionID) == .idle)
  #expect(store.session(id: source.sessionID)?.state == .paused)
  #expect(await service.recordedCancelCommands().count == 1)
  #expect(await service.queryCounts() == FeatureQueryCounts(library: 1, enjoying: 2, logbook: 1))
}

@MainActor
@Test func foreignInvalidationPreventsADelayedCancelReceiptFromRepopulatingDetails() async throws {
  let fixture = cancelFeatureFixture()
  let base = InMemoryTrackerService(fixture: fixture)
  let responseGate = FeatureResponseGate()
  let service = FeatureStoreProbe(
    base: base,
    cancelResponseGate: responseGate
  )
  let invalidations = TrackerInvalidationHub()
  let store = makeFeatureStore(
    service: service,
    sequence: FeatureCommandSequence([featureCommandID("000000000EAD")]),
    invalidations: invalidations
  )
  await store.load()
  let source = try #require(store.snapshot?.enjoying.continueItem)
  await store.loadItemDetail(id: source.itemID)
  await store.loadSessionDetail(id: source.sessionID)

  let cancellation = Task {
    await store.cancelEmptyTracking(
      sessionID: source.sessionID,
      itemID: source.itemID
    )
  }
  await responseGate.waitUntilBlocked()
  #expect(
    store.submission
      == .submitting(
        .cancelEmptyTracking(
          sessionID: source.sessionID,
          itemID: source.itemID
        )))
  let startReceipt = try await base.startTracking(
    StartTrackingCommand(
      id: featureCommandID("000000000EAE"),
      itemID: source.itemID,
      itemTrackingLifecycleBaseRevision: source.media.trackingLifecycleRevision,
      effectiveAt: fixture.referenceDate
    ))
  let newerSession = try #require(
    await base.trackingSessionDetail(id: startReceipt.sessionID)
  )
  await invalidations.invalidate(sourceID: UUID())
  try await waitUntil {
    store.sessionDetailState(id: source.sessionID) == .idle
      && store.itemDetailState(id: source.itemID) == .idle
  }

  await responseGate.release()
  await cancellation.value

  #expect(store.sessionDetailState(id: source.sessionID) == .idle)
  #expect(store.itemDetailState(id: source.itemID) == .idle)
  #expect(store.currentSession(itemID: source.itemID) == newerSession)
  #expect(store.session(id: source.sessionID) == nil)
}

@MainActor
private func makeFeatureStore(
  service: any TrackerServicing,
  sequence: FeatureCommandSequence = FeatureCommandSequence([
    featureCommandID("000000000B99")
  ]),
  invalidations: TrackerInvalidationHub = TrackerInvalidationHub(),
  civilNow: @escaping @MainActor () -> TrackerCivilNow = {
    TrackerCivilNow(
      instant: PreviewFixture.canonical.referenceDate,
      timeZone: TimeZoneID(rawValue: PreviewFixture.canonical.timeZoneIdentifier)!
    )
  }
) -> TrackerFeatureStore {
  TrackerFeatureStore(
    tracker: service,
    invalidations: invalidations,
    makeCommandID: { sequence.next() },
    now: { PreviewFixture.canonical.referenceDate },
    civilNow: civilNow
  )
}

@MainActor
private func waitUntil(
  timeout: Duration = .seconds(1),
  condition: @MainActor () -> Bool
) async throws {
  let clock = ContinuousClock()
  let deadline = clock.now.advanced(by: timeout)
  while !condition() {
    guard clock.now < deadline else {
      throw FeatureWaitError.timedOut
    }
    await Task.yield()
  }
}

private func featureDetailItem(title: String, revision: Int) -> MediaSummary {
  MediaSummary(
    id: LibraryItemID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DA0")!),
    title: title,
    subtitle: "Added locally",
    detail: "Not started",
    kind: .book,
    progressFraction: nil,
    assetName: "captured-book",
    trackingLifecycleRevision: revision
  )
}

private func featureDetailSession(item: MediaSummary) -> TrackingSessionSummary {
  TrackingSessionSummary(
    id: TrackingSessionID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DB0")!),
    media: item,
    mode: .justEnjoying,
    state: .active,
    startDate: PreviewFixture.canonical.referenceDate,
    lifecycleRevision: 0
  )
}

private func cancelFeatureFixture(
  state: TrackingSessionState = .active,
  mode: TrackingMode = .justEnjoying,
  progressBasis: ProgressProjectionBasis = .emptyV1
) -> TrackerFixture {
  let item = featureDetailItem(title: "Empty Just Enjoying", revision: 3)
  let session = featureSessionCopy(
    featureDetailSession(item: item),
    mode: mode,
    state: state,
    lifecycleRevision: state == .paused ? 4 : 3,
    progressBasis: progressBasis
  )
  return TrackerFixture(
    referenceDate: PreviewFixture.canonical.referenceDate,
    timeZoneIdentifier: PreviewFixture.canonical.timeZoneIdentifier,
    libraryHome: LibraryHomeSnapshot(
      upNext: item,
      lists: PreviewFixture.canonical.libraryHome.lists,
      recentlyActive: [item]
    ),
    enjoying: EnjoyingSnapshot(
      continueItem: state == .active ? session : nil,
      inProgress: [],
      paused: state == .paused ? [session] : []
    ),
    logbook: PreviewFixture.canonical.logbook,
    canonicalLibraryItems: [item],
    canonicalTrackingSessions: [session]
  )
}

private func featureSessionCopy(
  _ session: TrackingSessionSummary,
  id: TrackingSessionID? = nil,
  media: MediaSummary? = nil,
  mode: TrackingMode? = nil,
  state: TrackingSessionState? = nil,
  startDate: Date? = nil,
  lifecycleRevision: Int? = nil,
  progressBasis: ProgressProjectionBasis? = nil
) -> TrackingSessionSummary {
  TrackingSessionSummary(
    id: id ?? session.sessionID,
    media: media ?? session.media,
    mode: mode ?? session.mode,
    state: state ?? session.state,
    startDate: startDate ?? session.startDate,
    lifecycleRevision: lifecycleRevision ?? session.lifecycleRevision,
    progressBasis: progressBasis ?? session.progressBasis
  )
}

private func featureMediaCopy(
  _ media: MediaSummary,
  title: String
) -> MediaSummary {
  MediaSummary(
    id: media.itemID,
    title: title,
    subtitle: media.subtitle,
    detail: media.detail,
    kind: media.kind,
    progressFraction: media.progressFraction,
    assetName: media.assetName,
    trackingLifecycleRevision: media.trackingLifecycleRevision
  )
}

private func featureDetailLogEvent(item: MediaSummary) -> LogbookEntry {
  LogbookEntry(
    id: LogEventID(
      rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000DC0")!),
    itemID: item.itemID,
    title: item.title,
    eventDescription: "Logged",
    legacyOccurredAt: PreviewFixture.canonical.referenceDate,
    recordedAt: PreviewFixture.canonical.referenceDate,
    kind: item.kind,
    assetName: item.assetName
  )
}

@MainActor
private final class FeatureCivilNowProbe {
  let reading: TrackerCivilNow
  private(set) var readCount = 0

  init(reading: TrackerCivilNow) {
    self.reading = reading
  }

  func read() -> TrackerCivilNow {
    readCount += 1
    return reading
  }
}

private func synchronouslyWaitForSignal(_ signal: DispatchSemaphore) -> Bool {
  signal.wait(timeout: .now() + .seconds(1)) == .success
}

private func synchronouslyAllowEnqueuedWorkToSettle() {
  Thread.sleep(forTimeInterval: 0.02)
}

private enum FeatureWaitError: Error {
  case timedOut
}

@MainActor
private final class FeatureCommandSequence {
  private var ids: [CommandID]
  private(set) var generatedCount = 0

  init(_ ids: [CommandID]) {
    self.ids = ids
  }

  func next() -> CommandID {
    generatedCount += 1
    return ids.removeFirst()
  }
}

private struct FeatureQueryCounts: Equatable, Sendable {
  let library: Int
  let enjoying: Int
  let logbook: Int
}

private struct FeatureQuickLogReceiptOverrides: Sendable {
  var command: QuickLogCommand?
  var itemID: LibraryItemID?

  init(command: QuickLogCommand? = nil, itemID: LibraryItemID? = nil) {
    self.command = command
    self.itemID = itemID
  }
}

private enum FeatureCaptureReceiptCorruption: CaseIterable, Equatable, Sendable {
  case commandIdentity
  case derivedItemIdentity
  case nonFiniteCommitTime

  func applying(to receipt: CommandReceipt) -> CommandReceipt {
    CommandReceipt(
      commandID: self == .commandIdentity
        ? featureCommandID("000000000AC1")
        : receipt.commandID,
      itemID: self == .derivedItemIdentity
        ? LibraryItemID(rawValue: featureCommandID("000000000AC2").rawValue)
        : receipt.itemID,
      committedAt: self == .nonFiniteCommitTime
        ? Date(timeIntervalSinceReferenceDate: .infinity)
        : receipt.committedAt
    )
  }
}

private enum FeatureStartReceiptCorruption: CaseIterable, Equatable, Sendable {
  case command
  case itemIdentity
  case sessionIdentity
  case receiptRevision
  case itemRevision
  case nonFiniteCommitTime

  func applying(to receipt: StartTrackingReceipt) -> StartTrackingReceipt {
    let alternateCommand = StartTrackingCommand(
      id: featureCommandID("000000000BC1"),
      itemID: receipt.command.itemID,
      itemTrackingLifecycleBaseRevision: receipt.command.itemTrackingLifecycleBaseRevision,
      effectiveAt: receipt.command.effectiveAt
    )
    let alternateItem = MediaSummary(
      id: LibraryItemID(rawValue: featureCommandID("000000000BC2").rawValue),
      title: receipt.item.title,
      subtitle: receipt.item.subtitle,
      detail: receipt.item.detail,
      kind: receipt.item.kind,
      progressFraction: receipt.item.progressFraction,
      assetName: receipt.item.assetName,
      trackingLifecycleRevision: receipt.item.trackingLifecycleRevision
    )
    let alternateSessionID = TrackingSessionID(
      rawValue: featureCommandID("000000000BC3").rawValue
    )
    let nextRevision = receipt.itemTrackingLifecycleRevision + 1

    return StartTrackingReceipt(
      command: self == .command ? alternateCommand : receipt.command,
      item: self == .itemIdentity
        ? alternateItem
        : receipt.item.settingTrackingLifecycleRevision(
          self == .itemRevision ? nextRevision : receipt.item.trackingLifecycleRevision
        ),
      sessionID: self == .sessionIdentity ? alternateSessionID : receipt.sessionID,
      committedAt: self == .nonFiniteCommitTime
        ? Date(timeIntervalSinceReferenceDate: .infinity)
        : receipt.committedAt,
      itemTrackingLifecycleRevision: self == .receiptRevision
        ? nextRevision
        : receipt.itemTrackingLifecycleRevision
    )
  }
}

private enum FeatureProbeFailure: Error, Sendable {
  case cancelled
  case privateDiagnostic
  case responseUnknown

  func throwError() throws -> Never {
    switch self {
    case .cancelled:
      throw CancellationError()
    case .privateDiagnostic:
      throw FeaturePrivateDiagnosticError()
    case .responseUnknown:
      throw self
    }
  }
}

private struct FeaturePrivateDiagnosticError: LocalizedError, Sendable {
  var errorDescription: String? { "database-token-DO-NOT-LEAK" }
}

private actor FeatureResponseGate {
  private var blocked = false
  private var released = false
  private var blockedWaiters: [CheckedContinuation<Void, Never>] = []
  private var releaseWaiters: [CheckedContinuation<Void, Never>] = []

  func block() async {
    blocked = true
    let waiters = blockedWaiters
    blockedWaiters.removeAll()
    for waiter in waiters {
      waiter.resume()
    }
    guard !released else { return }
    await withCheckedContinuation { continuation in
      releaseWaiters.append(continuation)
    }
  }

  func waitUntilBlocked() async {
    guard !blocked else { return }
    await withCheckedContinuation { continuation in
      blockedWaiters.append(continuation)
    }
  }

  func release() {
    released = true
    let waiters = releaseWaiters
    releaseWaiters.removeAll()
    for waiter in waiters {
      waiter.resume()
    }
  }
}

private enum ItemDetailProbeResponse: Sendable {
  case value(MediaSummary?)
  case failure(FeatureProbeFailure)
}

private actor ItemDetailProbe: TrackerServicing {
  private let base: InMemoryTrackerService
  private let responses: [ItemDetailProbeResponse]
  private let blocksFirstCall: Bool
  private let currentSession: TrackingSessionSummary?
  private let returnSignal: DispatchSemaphore?
  private var detailCalls = 0
  private var startWaiters: [CheckedContinuation<Void, Never>] = []
  private var releaseWaiters: [CheckedContinuation<Void, Never>] = []
  private var firstCallStarted = false
  private var isReleased = false

  init(
    base: InMemoryTrackerService,
    responses: [ItemDetailProbeResponse],
    blocksFirstCall: Bool = false,
    currentSession: TrackingSessionSummary? = nil,
    returnSignal: DispatchSemaphore? = nil
  ) {
    self.base = base
    self.responses = responses
    self.blocksFirstCall = blocksFirstCall
    self.currentSession = currentSession
    self.returnSignal = returnSignal
  }

  func libraryHome() async throws -> LibraryHomeSnapshot {
    try await base.libraryHome()
  }

  func rootSnapshot() async throws -> TrackerRootSnapshot {
    try await base.rootSnapshot()
  }

  func enjoying() async throws -> EnjoyingSnapshot {
    try await base.enjoying()
  }

  func logbook() async throws -> LogbookSnapshot {
    try await base.logbook()
  }

  func libraryItemDetail(
    id: LibraryItemID
  ) async throws -> LibraryItemDetailSnapshot? {
    detailCalls += 1
    let call = detailCalls
    if blocksFirstCall && call == 1 {
      firstCallStarted = true
      let waiters = startWaiters
      startWaiters.removeAll()
      for waiter in waiters {
        waiter.resume()
      }
      if !isReleased {
        await withCheckedContinuation { continuation in
          releaseWaiters.append(continuation)
        }
      }
    }
    guard responses.indices.contains(call - 1) else {
      return try await base.libraryItemDetail(id: id)
    }
    switch responses[call - 1] {
    case .value(let item):
      returnSignal?.signal()
      return item.map {
        LibraryItemDetailSnapshot(item: $0, currentSession: currentSession)
      }
    case .failure(let failure):
      returnSignal?.signal()
      try failure.throwError()
    }
  }

  func trackingSessionDetail(
    id: TrackingSessionID
  ) async throws -> TrackingSessionSummary? {
    try await base.trackingSessionDetail(id: id)
  }

  func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
    try await base.logEventDetail(id: id)
  }

  func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt {
    try await base.capture(command)
  }

  func startTracking(_ command: StartTrackingCommand) async throws -> StartTrackingReceipt {
    try await base.startTracking(command)
  }

  func quickLog(_ command: QuickLogCommand) async throws -> QuickLogReceipt {
    try await base.quickLog(command)
  }

  func pauseTracking(_ command: PauseTrackingCommand) async throws -> PauseTrackingReceipt {
    try await base.pauseTracking(command)
  }

  func resumeTracking(_ command: ResumeTrackingCommand) async throws -> ResumeTrackingReceipt {
    try await base.resumeTracking(command)
  }

  func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand
  ) async throws -> CancelEmptyTrackingReceipt {
    try await base.cancelEmptyTracking(command)
  }

  func waitUntilItemDetailStarts() async {
    if firstCallStarted { return }
    await withCheckedContinuation { continuation in
      startWaiters.append(continuation)
    }
  }

  func releaseItemDetail() {
    isReleased = true
    let waiters = releaseWaiters
    releaseWaiters.removeAll()
    for waiter in waiters {
      waiter.resume()
    }
  }

  func itemDetailCallCount() -> Int {
    detailCalls
  }
}

private enum StableRouteDetailProbeResponse<Value: Sendable>: Sendable {
  case value(Value?)
  case failure(FeatureProbeFailure)
}

private actor StableRouteDetailProbe: TrackerServicing {
  private let base: InMemoryTrackerService
  private let sessionResponse: StableRouteDetailProbeResponse<TrackingSessionSummary>
  private let logEventResponse: StableRouteDetailProbeResponse<LogbookEntry>
  private let quickLogResponseUnknownAfterCommitCalls: Set<Int>
  private var quickLogCommands: [QuickLogCommand] = []

  init(
    base: InMemoryTrackerService,
    sessionResponse: StableRouteDetailProbeResponse<TrackingSessionSummary>,
    logEventResponse: StableRouteDetailProbeResponse<LogbookEntry>,
    quickLogResponseUnknownAfterCommitCalls: Set<Int> = []
  ) {
    self.base = base
    self.sessionResponse = sessionResponse
    self.logEventResponse = logEventResponse
    self.quickLogResponseUnknownAfterCommitCalls = quickLogResponseUnknownAfterCommitCalls
  }

  func libraryHome() async throws -> LibraryHomeSnapshot {
    try await base.libraryHome()
  }

  func rootSnapshot() async throws -> TrackerRootSnapshot {
    try await base.rootSnapshot()
  }

  func enjoying() async throws -> EnjoyingSnapshot {
    try await base.enjoying()
  }

  func logbook() async throws -> LogbookSnapshot {
    try await base.logbook()
  }

  func libraryItemDetail(
    id: LibraryItemID
  ) async throws -> LibraryItemDetailSnapshot? {
    try await base.libraryItemDetail(id: id)
  }

  func trackingSessionDetail(
    id: TrackingSessionID
  ) async throws -> TrackingSessionSummary? {
    switch sessionResponse {
    case .value(let session):
      session
    case .failure(let failure):
      try failure.throwError()
    }
  }

  func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
    switch logEventResponse {
    case .value(let logEvent):
      logEvent
    case .failure(let failure):
      try failure.throwError()
    }
  }

  func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt {
    try await base.capture(command)
  }

  func startTracking(_ command: StartTrackingCommand) async throws -> StartTrackingReceipt {
    try await base.startTracking(command)
  }

  func quickLog(_ command: QuickLogCommand) async throws -> QuickLogReceipt {
    quickLogCommands.append(command)
    let receipt = QuickLogReceipt(
      command: command,
      itemID: command.itemID,
      logEventID: LogEventID(rawValue: command.id.rawValue),
      committedAt: PreviewFixture.canonical.referenceDate
    )
    if quickLogResponseUnknownAfterCommitCalls.contains(quickLogCommands.count) {
      try FeatureProbeFailure.responseUnknown.throwError()
    }
    return receipt
  }

  func pauseTracking(_ command: PauseTrackingCommand) async throws -> PauseTrackingReceipt {
    try await base.pauseTracking(command)
  }

  func resumeTracking(_ command: ResumeTrackingCommand) async throws -> ResumeTrackingReceipt {
    try await base.resumeTracking(command)
  }

  func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand
  ) async throws -> CancelEmptyTrackingReceipt {
    try await base.cancelEmptyTracking(command)
  }

  func recordedQuickLogCommands() -> [QuickLogCommand] {
    quickLogCommands
  }
}

private actor FeatureStoreProbe: TrackerServicing {
  private let base: InMemoryTrackerService
  private let nilSessionDetailIDs: Set<TrackingSessionID>
  private let libraryFailures: [Int: FeatureProbeFailure]
  private let logbookFailures: [Int: FeatureProbeFailure]
  private let enjoyingResponseGate: FeatureResponseGate?
  private let enjoyingResponseGateCalls: Set<Int>
  private let captureResponseUnknownAfterCommitCalls: Set<Int>
  private let captureReceiptCorruptions: [Int: FeatureCaptureReceiptCorruption]
  private let startReceiptCorruptions: [Int: FeatureStartReceiptCorruption]
  private let quickLogResponseUnknownAfterCommitCalls: Set<Int>
  private let quickLogCancellationAfterCommitCalls: Set<Int>
  private let quickLogReceiptCommandOverrides: [Int: QuickLogCommand]
  private let quickLogReceiptItemIDOverrides: [Int: LibraryItemID]
  private let quickLogReceiptEventIDOverrides: [Int: LogEventID]
  private let quickLogReceiptCommittedAtOverrides: [Int: Date]
  private let pauseFailuresBeforeCommit: [Int: TrackerCommandError]
  private let pauseResponseUnknownAfterCommitCalls: Set<Int>
  private let pauseResponseGate: FeatureResponseGate?
  private let pauseReceiptSessionOverride: TrackingSessionSummary?
  private let pauseReceiptCommittedAtOverrides: [Int: Date]
  private let resumeFailuresBeforeCommit: [Int: TrackerCommandError]
  private let resumeResponseUnknownAfterCommitCalls: Set<Int>
  private let resumeReceiptSessionOverride: TrackingSessionSummary?
  private let resumeReceiptCommittedAtOverrides: [Int: Date]
  private let cancelFailuresBeforeCommit: [Int: TrackerCommandError]
  private let cancelResponseUnknownAfterCommitCalls: Set<Int>
  private let cancelResponseGate: FeatureResponseGate?
  private let cancelReceiptCommandOverrides: [Int: CancelEmptyTrackingCommand]
  private let cancelReceiptSessionOverrides: [Int: TrackingSessionSummary]
  private let cancelReceiptCommittedAtOverrides: [Int: Date]
  private var libraryCallCount = 0
  private var enjoyingCallCount = 0
  private var logbookCallCount = 0
  private var captureCommands: [CaptureItemCommand] = []
  private var startCommands: [StartTrackingCommand] = []
  private var quickLogCommands: [QuickLogCommand] = []
  private var pauseCommands: [PauseTrackingCommand] = []
  private var resumeCommands: [ResumeTrackingCommand] = []
  private var cancelCommands: [CancelEmptyTrackingCommand] = []

  init(
    base: InMemoryTrackerService,
    nilSessionDetailIDs: Set<TrackingSessionID> = [],
    libraryFailures: [Int: FeatureProbeFailure] = [:],
    logbookFailures: [Int: FeatureProbeFailure] = [:],
    enjoyingResponseGate: FeatureResponseGate? = nil,
    enjoyingResponseGateCalls: Set<Int> = [],
    captureResponseUnknownAfterCommitCalls: Set<Int> = [],
    captureReceiptCorruptions: [Int: FeatureCaptureReceiptCorruption] = [:],
    startReceiptCorruptions: [Int: FeatureStartReceiptCorruption] = [:],
    quickLogResponseUnknownAfterCommitCalls: Set<Int> = [],
    quickLogCancellationAfterCommitCalls: Set<Int> = [],
    quickLogReceiptCommandOverrides: [Int: QuickLogCommand] = [:],
    quickLogReceiptItemIDOverrides: [Int: LibraryItemID] = [:],
    quickLogReceiptEventIDOverrides: [Int: LogEventID] = [:],
    quickLogReceiptCommittedAtOverrides: [Int: Date] = [:],
    pauseFailuresBeforeCommit: [Int: TrackerCommandError] = [:],
    pauseResponseUnknownAfterCommitCalls: Set<Int> = [],
    pauseResponseGate: FeatureResponseGate? = nil,
    pauseReceiptSessionOverride: TrackingSessionSummary? = nil,
    pauseReceiptCommittedAtOverrides: [Int: Date] = [:],
    resumeFailuresBeforeCommit: [Int: TrackerCommandError] = [:],
    resumeResponseUnknownAfterCommitCalls: Set<Int> = [],
    resumeReceiptSessionOverride: TrackingSessionSummary? = nil,
    resumeReceiptCommittedAtOverrides: [Int: Date] = [:],
    cancelFailuresBeforeCommit: [Int: TrackerCommandError] = [:],
    cancelResponseUnknownAfterCommitCalls: Set<Int> = [],
    cancelResponseGate: FeatureResponseGate? = nil,
    cancelReceiptCommandOverrides: [Int: CancelEmptyTrackingCommand] = [:],
    cancelReceiptSessionOverrides: [Int: TrackingSessionSummary] = [:],
    cancelReceiptCommittedAtOverrides: [Int: Date] = [:]
  ) {
    self.base = base
    self.nilSessionDetailIDs = nilSessionDetailIDs
    self.libraryFailures = libraryFailures
    self.logbookFailures = logbookFailures
    self.enjoyingResponseGate = enjoyingResponseGate
    self.enjoyingResponseGateCalls = enjoyingResponseGateCalls
    self.captureResponseUnknownAfterCommitCalls = captureResponseUnknownAfterCommitCalls
    self.captureReceiptCorruptions = captureReceiptCorruptions
    self.startReceiptCorruptions = startReceiptCorruptions
    self.quickLogResponseUnknownAfterCommitCalls = quickLogResponseUnknownAfterCommitCalls
    self.quickLogCancellationAfterCommitCalls = quickLogCancellationAfterCommitCalls
    self.quickLogReceiptCommandOverrides = quickLogReceiptCommandOverrides
    self.quickLogReceiptItemIDOverrides = quickLogReceiptItemIDOverrides
    self.quickLogReceiptEventIDOverrides = quickLogReceiptEventIDOverrides
    self.quickLogReceiptCommittedAtOverrides = quickLogReceiptCommittedAtOverrides
    self.pauseFailuresBeforeCommit = pauseFailuresBeforeCommit
    self.pauseResponseUnknownAfterCommitCalls = pauseResponseUnknownAfterCommitCalls
    self.pauseResponseGate = pauseResponseGate
    self.pauseReceiptSessionOverride = pauseReceiptSessionOverride
    self.pauseReceiptCommittedAtOverrides = pauseReceiptCommittedAtOverrides
    self.resumeFailuresBeforeCommit = resumeFailuresBeforeCommit
    self.resumeResponseUnknownAfterCommitCalls = resumeResponseUnknownAfterCommitCalls
    self.resumeReceiptSessionOverride = resumeReceiptSessionOverride
    self.resumeReceiptCommittedAtOverrides = resumeReceiptCommittedAtOverrides
    self.cancelFailuresBeforeCommit = cancelFailuresBeforeCommit
    self.cancelResponseUnknownAfterCommitCalls = cancelResponseUnknownAfterCommitCalls
    self.cancelResponseGate = cancelResponseGate
    self.cancelReceiptCommandOverrides = cancelReceiptCommandOverrides
    self.cancelReceiptSessionOverrides = cancelReceiptSessionOverrides
    self.cancelReceiptCommittedAtOverrides = cancelReceiptCommittedAtOverrides
  }

  func libraryHome() async throws -> LibraryHomeSnapshot {
    libraryCallCount += 1
    if let failure = libraryFailures[libraryCallCount] {
      try failure.throwError()
    }
    return try await base.libraryHome()
  }

  func rootSnapshot() async throws -> TrackerRootSnapshot {
    libraryCallCount += 1
    enjoyingCallCount += 1
    logbookCallCount += 1
    if let failure = libraryFailures[libraryCallCount] {
      try failure.throwError()
    }
    if let failure = logbookFailures[logbookCallCount] {
      try failure.throwError()
    }
    if enjoyingResponseGateCalls.contains(enjoyingCallCount),
      let enjoyingResponseGate
    {
      await enjoyingResponseGate.block()
    }
    return try await base.rootSnapshot()
  }

  func enjoying() async throws -> EnjoyingSnapshot {
    enjoyingCallCount += 1
    if enjoyingResponseGateCalls.contains(enjoyingCallCount),
      let enjoyingResponseGate
    {
      await enjoyingResponseGate.block()
    }
    return try await base.enjoying()
  }

  func logbook() async throws -> LogbookSnapshot {
    logbookCallCount += 1
    if let failure = logbookFailures[logbookCallCount] {
      try failure.throwError()
    }
    return try await base.logbook()
  }

  func libraryItemDetail(
    id: LibraryItemID
  ) async throws -> LibraryItemDetailSnapshot? {
    try await base.libraryItemDetail(id: id)
  }

  func trackingSessionDetail(
    id: TrackingSessionID
  ) async throws -> TrackingSessionSummary? {
    if nilSessionDetailIDs.contains(id) {
      return nil
    }
    return try await base.trackingSessionDetail(id: id)
  }

  func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
    try await base.logEventDetail(id: id)
  }

  func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt {
    captureCommands.append(command)
    let baseReceipt = try await base.capture(command)
    let receipt =
      captureReceiptCorruptions[captureCommands.count]?.applying(to: baseReceipt)
      ?? baseReceipt
    if captureResponseUnknownAfterCommitCalls.contains(captureCommands.count) {
      try FeatureProbeFailure.responseUnknown.throwError()
    }
    return receipt
  }

  func startTracking(_ command: StartTrackingCommand) async throws -> StartTrackingReceipt {
    startCommands.append(command)
    let receipt = try await base.startTracking(command)
    return startReceiptCorruptions[startCommands.count]?.applying(to: receipt) ?? receipt
  }

  func quickLog(_ command: QuickLogCommand) async throws -> QuickLogReceipt {
    quickLogCommands.append(command)
    let call = quickLogCommands.count
    let baseReceipt = try await base.quickLog(command)
    let receipt = QuickLogReceipt(
      command: quickLogReceiptCommandOverrides[call] ?? baseReceipt.command,
      itemID: quickLogReceiptItemIDOverrides[call] ?? baseReceipt.itemID,
      logEventID: quickLogReceiptEventIDOverrides[call] ?? baseReceipt.logEventID,
      committedAt: quickLogReceiptCommittedAtOverrides[call] ?? baseReceipt.committedAt
    )
    if quickLogResponseUnknownAfterCommitCalls.contains(call) {
      try FeatureProbeFailure.responseUnknown.throwError()
    }
    if quickLogCancellationAfterCommitCalls.contains(call) {
      throw CancellationError()
    }
    return receipt
  }

  func pauseTracking(_ command: PauseTrackingCommand) async throws -> PauseTrackingReceipt {
    pauseCommands.append(command)
    let call = pauseCommands.count
    if let error = pauseFailuresBeforeCommit[call] {
      throw error
    }
    let baseReceipt = try await base.pauseTracking(command)
    let receipt = PauseTrackingReceipt(
      command: baseReceipt.command,
      session: pauseReceiptSessionOverride ?? baseReceipt.session,
      committedAt: pauseReceiptCommittedAtOverrides[call] ?? baseReceipt.committedAt
    )
    if let pauseResponseGate {
      await pauseResponseGate.block()
    }
    if pauseResponseUnknownAfterCommitCalls.contains(call) {
      try FeatureProbeFailure.responseUnknown.throwError()
    }
    return receipt
  }

  func resumeTracking(_ command: ResumeTrackingCommand) async throws -> ResumeTrackingReceipt {
    resumeCommands.append(command)
    let call = resumeCommands.count
    if let error = resumeFailuresBeforeCommit[call] {
      throw error
    }
    let baseReceipt = try await base.resumeTracking(command)
    let receipt = ResumeTrackingReceipt(
      command: baseReceipt.command,
      session: resumeReceiptSessionOverride ?? baseReceipt.session,
      committedAt: resumeReceiptCommittedAtOverrides[call] ?? baseReceipt.committedAt
    )
    if resumeResponseUnknownAfterCommitCalls.contains(call) {
      try FeatureProbeFailure.responseUnknown.throwError()
    }
    return receipt
  }

  func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand
  ) async throws -> CancelEmptyTrackingReceipt {
    cancelCommands.append(command)
    let call = cancelCommands.count
    if let error = cancelFailuresBeforeCommit[call] {
      throw error
    }
    let baseReceipt = try await base.cancelEmptyTracking(command)
    let receipt = CancelEmptyTrackingReceipt(
      command: cancelReceiptCommandOverrides[call] ?? baseReceipt.command,
      session: cancelReceiptSessionOverrides[call] ?? baseReceipt.session,
      committedAt: cancelReceiptCommittedAtOverrides[call] ?? baseReceipt.committedAt
    )
    if let cancelResponseGate {
      await cancelResponseGate.block()
    }
    if cancelResponseUnknownAfterCommitCalls.contains(call) {
      try FeatureProbeFailure.responseUnknown.throwError()
    }
    return receipt
  }

  func queryCounts() -> FeatureQueryCounts {
    FeatureQueryCounts(
      library: libraryCallCount,
      enjoying: enjoyingCallCount,
      logbook: logbookCallCount
    )
  }

  func recordedCaptureCommands() -> [CaptureItemCommand] {
    captureCommands
  }

  func recordedStartCommands() -> [StartTrackingCommand] {
    startCommands
  }

  func recordedQuickLogCommands() -> [QuickLogCommand] {
    quickLogCommands
  }

  func recordedPauseCommands() -> [PauseTrackingCommand] {
    pauseCommands
  }

  func recordedResumeCommands() -> [ResumeTrackingCommand] {
    resumeCommands
  }

  func recordedCancelCommands() -> [CancelEmptyTrackingCommand] {
    cancelCommands
  }
}

private actor BlockingQuickLogService: TrackerServicing {
  private let base: InMemoryTrackerService
  private var quickLogCalls = 0
  private var startWaiters: [CheckedContinuation<Void, Never>] = []
  private var releaseWaiters: [CheckedContinuation<Void, Never>] = []
  private var isReleased = false

  init(base: InMemoryTrackerService) {
    self.base = base
  }

  func libraryHome() async throws -> LibraryHomeSnapshot {
    try await base.libraryHome()
  }

  func rootSnapshot() async throws -> TrackerRootSnapshot {
    try await base.rootSnapshot()
  }

  func enjoying() async throws -> EnjoyingSnapshot {
    try await base.enjoying()
  }

  func logbook() async throws -> LogbookSnapshot {
    try await base.logbook()
  }

  func libraryItemDetail(
    id: LibraryItemID
  ) async throws -> LibraryItemDetailSnapshot? {
    try await base.libraryItemDetail(id: id)
  }

  func trackingSessionDetail(
    id: TrackingSessionID
  ) async throws -> TrackingSessionSummary? {
    try await base.trackingSessionDetail(id: id)
  }

  func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
    try await base.logEventDetail(id: id)
  }

  func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt {
    try await base.capture(command)
  }

  func startTracking(_ command: StartTrackingCommand) async throws -> StartTrackingReceipt {
    try await base.startTracking(command)
  }

  func quickLog(_ command: QuickLogCommand) async throws -> QuickLogReceipt {
    quickLogCalls += 1
    let waiters = startWaiters
    startWaiters.removeAll()
    for waiter in waiters {
      waiter.resume()
    }
    if !isReleased {
      await withCheckedContinuation { continuation in
        releaseWaiters.append(continuation)
      }
    }
    return try await base.quickLog(command)
  }

  func pauseTracking(_ command: PauseTrackingCommand) async throws -> PauseTrackingReceipt {
    try await base.pauseTracking(command)
  }

  func resumeTracking(_ command: ResumeTrackingCommand) async throws -> ResumeTrackingReceipt {
    try await base.resumeTracking(command)
  }

  func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand
  ) async throws -> CancelEmptyTrackingReceipt {
    try await base.cancelEmptyTracking(command)
  }

  func waitUntilQuickLogStarts() async {
    if quickLogCalls > 0 { return }
    await withCheckedContinuation { continuation in
      startWaiters.append(continuation)
    }
  }

  func releaseQuickLog() {
    isReleased = true
    let waiters = releaseWaiters
    releaseWaiters.removeAll()
    for waiter in waiters {
      waiter.resume()
    }
  }

  func quickLogCallCount() -> Int {
    quickLogCalls
  }
}

private actor BlockingInitialLoadService: TrackerServicing {
  private let base: InMemoryTrackerService
  private let blockedLibraryCall: Int
  private var libraryCalls = 0
  private var startWaiters: [CheckedContinuation<Void, Never>] = []
  private var releaseWaiters: [CheckedContinuation<Void, Never>] = []
  private var blockedQueryStarted = false
  private var isReleased = false
  private var quickLogCalls = 0

  init(base: InMemoryTrackerService, blockedLibraryCall: Int = 1) {
    self.base = base
    self.blockedLibraryCall = blockedLibraryCall
  }

  func libraryHome() async throws -> LibraryHomeSnapshot {
    libraryCalls += 1
    await blockLibraryQueryIfNeeded(call: libraryCalls)
    return try await base.libraryHome()
  }

  func rootSnapshot() async throws -> TrackerRootSnapshot {
    libraryCalls += 1
    await blockLibraryQueryIfNeeded(call: libraryCalls)
    return try await base.rootSnapshot()
  }

  func enjoying() async throws -> EnjoyingSnapshot {
    try await base.enjoying()
  }

  func logbook() async throws -> LogbookSnapshot {
    try await base.logbook()
  }

  func libraryItemDetail(
    id: LibraryItemID
  ) async throws -> LibraryItemDetailSnapshot? {
    try await base.libraryItemDetail(id: id)
  }

  func trackingSessionDetail(
    id: TrackingSessionID
  ) async throws -> TrackingSessionSummary? {
    try await base.trackingSessionDetail(id: id)
  }

  func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
    try await base.logEventDetail(id: id)
  }

  func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt {
    try await base.capture(command)
  }

  func startTracking(_ command: StartTrackingCommand) async throws -> StartTrackingReceipt {
    try await base.startTracking(command)
  }

  func quickLog(_ command: QuickLogCommand) async throws -> QuickLogReceipt {
    quickLogCalls += 1
    return try await base.quickLog(command)
  }

  func pauseTracking(_ command: PauseTrackingCommand) async throws -> PauseTrackingReceipt {
    try await base.pauseTracking(command)
  }

  func resumeTracking(_ command: ResumeTrackingCommand) async throws -> ResumeTrackingReceipt {
    try await base.resumeTracking(command)
  }

  func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand
  ) async throws -> CancelEmptyTrackingReceipt {
    try await base.cancelEmptyTracking(command)
  }

  func waitUntilLibraryQueryStarts() async {
    if blockedQueryStarted { return }
    await withCheckedContinuation { continuation in
      startWaiters.append(continuation)
    }
  }

  func releaseLibraryQuery() {
    isReleased = true
    let waiters = releaseWaiters
    releaseWaiters.removeAll()
    for waiter in waiters {
      waiter.resume()
    }
  }

  func quickLogCallCount() -> Int {
    quickLogCalls
  }

  private func blockLibraryQueryIfNeeded(call: Int) async {
    guard call == blockedLibraryCall else { return }
    blockedQueryStarted = true
    let waiters = startWaiters
    startWaiters.removeAll()
    for waiter in waiters {
      waiter.resume()
    }
    if !isReleased {
      await withCheckedContinuation { continuation in
        releaseWaiters.append(continuation)
      }
    }
  }
}

private actor BlockingLogbookRefreshService: TrackerServicing {
  private let base: InMemoryTrackerService
  private var logbookCalls = 0
  private var quickLogCalls = 0
  private var startWaiters: [CheckedContinuation<Void, Never>] = []
  private var releaseWaiters: [CheckedContinuation<Void, Never>] = []
  private var refreshStarted = false
  private var isReleased = false

  init(base: InMemoryTrackerService) {
    self.base = base
  }

  func libraryHome() async throws -> LibraryHomeSnapshot {
    try await base.libraryHome()
  }

  func rootSnapshot() async throws -> TrackerRootSnapshot {
    logbookCalls += 1
    await blockLogbookQueryIfNeeded(call: logbookCalls)
    return try await base.rootSnapshot()
  }

  func enjoying() async throws -> EnjoyingSnapshot {
    try await base.enjoying()
  }

  func logbook() async throws -> LogbookSnapshot {
    logbookCalls += 1
    await blockLogbookQueryIfNeeded(call: logbookCalls)
    return try await base.logbook()
  }

  func libraryItemDetail(
    id: LibraryItemID
  ) async throws -> LibraryItemDetailSnapshot? {
    try await base.libraryItemDetail(id: id)
  }

  func trackingSessionDetail(
    id: TrackingSessionID
  ) async throws -> TrackingSessionSummary? {
    try await base.trackingSessionDetail(id: id)
  }

  func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
    try await base.logEventDetail(id: id)
  }

  func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt {
    try await base.capture(command)
  }

  func startTracking(_ command: StartTrackingCommand) async throws -> StartTrackingReceipt {
    try await base.startTracking(command)
  }

  func quickLog(_ command: QuickLogCommand) async throws -> QuickLogReceipt {
    quickLogCalls += 1
    return try await base.quickLog(command)
  }

  func pauseTracking(_ command: PauseTrackingCommand) async throws -> PauseTrackingReceipt {
    try await base.pauseTracking(command)
  }

  func resumeTracking(_ command: ResumeTrackingCommand) async throws -> ResumeTrackingReceipt {
    try await base.resumeTracking(command)
  }

  func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand
  ) async throws -> CancelEmptyTrackingReceipt {
    try await base.cancelEmptyTracking(command)
  }

  func waitUntilLogbookRefreshStarts() async {
    if refreshStarted { return }
    await withCheckedContinuation { continuation in
      startWaiters.append(continuation)
    }
  }

  func releaseLogbookRefresh() {
    isReleased = true
    let waiters = releaseWaiters
    releaseWaiters.removeAll()
    for waiter in waiters {
      waiter.resume()
    }
  }

  func quickLogCallCount() -> Int {
    quickLogCalls
  }

  private func blockLogbookQueryIfNeeded(call: Int) async {
    guard call == 2 else { return }
    refreshStarted = true
    let waiters = startWaiters
    startWaiters.removeAll()
    for waiter in waiters {
      waiter.resume()
    }
    if !isReleased {
      await withCheckedContinuation { continuation in
        releaseWaiters.append(continuation)
      }
    }
  }
}

private actor SplitGenerationTrackerService: TrackerServicing {
  private let before: TrackerFeatureSnapshot
  private let after: TrackerFeatureSnapshot
  private let base = InMemoryTrackerService(fixture: PreviewFixture.canonical)

  init(before: TrackerFeatureSnapshot, after: TrackerFeatureSnapshot) {
    self.before = before
    self.after = after
  }

  func libraryHome() async throws -> LibraryHomeSnapshot {
    before.library
  }

  func rootSnapshot() async throws -> TrackerRootSnapshot {
    TrackerRootSnapshot(
      library: before.library,
      enjoying: before.enjoying,
      logbook: before.logbook
    )
  }

  func enjoying() async throws -> EnjoyingSnapshot {
    after.enjoying
  }

  func logbook() async throws -> LogbookSnapshot {
    after.logbook
  }

  func libraryItemDetail(
    id: LibraryItemID
  ) async throws -> LibraryItemDetailSnapshot? {
    try await base.libraryItemDetail(id: id)
  }

  func trackingSessionDetail(
    id: TrackingSessionID
  ) async throws -> TrackingSessionSummary? {
    try await base.trackingSessionDetail(id: id)
  }

  func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
    try await base.logEventDetail(id: id)
  }

  func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt {
    try await base.capture(command)
  }

  func startTracking(_ command: StartTrackingCommand) async throws -> StartTrackingReceipt {
    try await base.startTracking(command)
  }

  func quickLog(_ command: QuickLogCommand) async throws -> QuickLogReceipt {
    try await base.quickLog(command)
  }

  func pauseTracking(_ command: PauseTrackingCommand) async throws -> PauseTrackingReceipt {
    try await base.pauseTracking(command)
  }

  func resumeTracking(_ command: ResumeTrackingCommand) async throws -> ResumeTrackingReceipt {
    try await base.resumeTracking(command)
  }

  func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand
  ) async throws -> CancelEmptyTrackingReceipt {
    try await base.cancelEmptyTracking(command)
  }
}

private actor PostStartSplitGenerationTrackerService: TrackerServicing {
  private let base: InMemoryTrackerService
  private let preStartLibrary: LibraryHomeSnapshot
  private var rootCalls = 0
  private var libraryCalls = 0
  private var enjoyingCalls = 0
  private var logbookCalls = 0

  init(base: InMemoryTrackerService, preStartLibrary: LibraryHomeSnapshot) {
    self.base = base
    self.preStartLibrary = preStartLibrary
  }

  func rootSnapshot() async throws -> TrackerRootSnapshot {
    rootCalls += 1
    return try await base.rootSnapshot()
  }

  func libraryHome() async throws -> LibraryHomeSnapshot {
    libraryCalls += 1
    return preStartLibrary
  }

  func enjoying() async throws -> EnjoyingSnapshot {
    enjoyingCalls += 1
    return try await base.enjoying()
  }

  func logbook() async throws -> LogbookSnapshot {
    logbookCalls += 1
    return try await base.logbook()
  }

  func libraryItemDetail(
    id: LibraryItemID
  ) async throws -> LibraryItemDetailSnapshot? {
    try await base.libraryItemDetail(id: id)
  }

  func trackingSessionDetail(
    id: TrackingSessionID
  ) async throws -> TrackingSessionSummary? {
    try await base.trackingSessionDetail(id: id)
  }

  func logEventDetail(id: LogEventID) async throws -> LogbookEntry? {
    try await base.logEventDetail(id: id)
  }

  func capture(_ command: CaptureItemCommand) async throws -> CommandReceipt {
    try await base.capture(command)
  }

  func startTracking(_ command: StartTrackingCommand) async throws -> StartTrackingReceipt {
    try await base.startTracking(command)
  }

  func quickLog(_ command: QuickLogCommand) async throws -> QuickLogReceipt {
    try await base.quickLog(command)
  }

  func pauseTracking(_ command: PauseTrackingCommand) async throws -> PauseTrackingReceipt {
    try await base.pauseTracking(command)
  }

  func resumeTracking(_ command: ResumeTrackingCommand) async throws -> ResumeTrackingReceipt {
    try await base.resumeTracking(command)
  }

  func cancelEmptyTracking(
    _ command: CancelEmptyTrackingCommand
  ) async throws -> CancelEmptyTrackingReceipt {
    try await base.cancelEmptyTracking(command)
  }

  func rootAndIndividualQueryCounts() -> [Int] {
    [rootCalls, libraryCalls, enjoyingCalls, logbookCalls]
  }
}

extension TrackerFeatureSnapshot {
  fileprivate init(fixture: TrackerFixture) {
    self.init(
      library: fixture.libraryHome,
      enjoying: fixture.enjoying,
      logbook: fixture.logbook
    )
  }
}

extension Array {
  fileprivate var only: Element? {
    count == 1 ? first : nil
  }
}

private func featureCommandID(_ suffix: String) -> CommandID {
  CommandID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-\(suffix)")!)
}
