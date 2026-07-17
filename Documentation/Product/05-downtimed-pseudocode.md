# DownTimed Domain and Service Pseudocode

This document defines behavior contracts before Swift implementation. It is
language-neutral but intentionally typed. UI surfaces, App Intents,
notification actions, any separately approved widget/extension, and future
integrations must call these same commands; none may mutate persistence
directly.

See [domain and sync](04-downtimed-domain-and-sync.md) for entity ownership and
[test strategy](08-test-and-release-strategy.md) for the mapped evidence.

## Conventions

```text
Result<T> = Success(T) | Failure(DomainError)

DomainError =
    Validation(code, field?, recovery)
  | NotFound(entity, id)
  | Conflict(reference: ConflictReference, recovery)
  | Duplicate(canonicalID, candidates)
  | Permission(capability, recovery)
  | Offline(operation, retryable)
  | Provider(provider, code, retryable, retryAfter?)
  | Storage(code, recovery)
  | Corruption(entity, id, recovery)
  | Migration(fromVersion, toVersion, recovery)
  | Cancelled

ConflictReference =
    persisted(id)
  | inlinePreview(kind, immutableDigest, safeSummary)

// Passing a stable conflict/operation/entity ID is shorthand for persisted(id).

OperationEnvelope {
  operationID: UUID
  idempotencyKey: String
  commandDigest: SHA256
  accountNamespace: String
  storeBindingID: UUID
  storeGeneration: Int
  deviceID: UUID
  aggregateID: UUID?
  baseRevision: Revision?
  occurredAt: Instant
  recordedAt: Instant
  localTimeZone: TimeZoneID
  source: CommandSource
  schemaVersion: Int
}

CommandSource =
  app | widget | appIntent | shortcut | shareExtension |
  notification | import(source) | cloud(device) | trakt |
  provider(providerID) | providerRefresh(providerID?) |
  podcastFeed(showID?) | backgroundJob(kind)

EventScope =
  canonicalSyncable | canonicalLocal | deviceOperational

FUNCTION classifyEventScope(event)
  canonicalSyncable = authored/domain fact allowed in private CloudKit and in
    portable backup/export under its field policy
  canonicalLocal = canonical fact deliberately excluded from CloudKit but
    included only in backup/export when its declared policy permits
  deviceOperational = download, timer, credential binding, system receipt,
    local lease, cache, or other rebuildable/device-bound fact; never CloudKit,
    adapter, portable backup/export, cross-device restore, or semantic rebuild
  REQUIRE every event type has one compile-time-declared scope
  REQUIRE these kinds are deviceOperational at minimum:
    DeviceDownloadRequested | DeviceDownloadCancelled |
    DeviceDownloadRemovalRequested | DeviceSleepTimerSet |
    DeviceSleepTimerCancelled | NotificationDeliveryScheduled |
    NotificationDeliveryRemoved | DeviceCredentialBindingReceipt
  REQUIRE user-authored progress, completion, LogEvent, rating, note, list,
    Planner, policy, and tombstone semantics are never mislabeled merely to
    avoid implementing their declared sync/backup field policy
  RETURN declared scope
END

FUNCTION signOperationalPreview(unsignedPreview)
  REQUIRE unsignedPreview.signature is absent
  REQUIRE unsignedPreview.issuedAt came from trusted clock.now
  REQUIRE unsignedPreview.expiresAt > unsignedPreview.issuedAt
  signedPayload = canonicalEncode(
    domain = "DownTimedOperationalPreview/v1",
    immutableWhitelistedFields = unsignedPreview excluding [
      signature,
      signedPayloadDigest,
      storageMetadata,
      accessTimestamps
    ]
  )
  signedPayloadDigest = SHA256(signedPayload)
  signature = previewSigner.sign(signedPayloadDigest)
  RETURN unsignedPreview.with(signedPayloadDigest, signature)
END

FUNCTION verifyOperationalPreview(preview, envelope)
  REQUIRE preview.accountNamespace == envelope.accountNamespace
  REQUIRE preview.storeBindingID == envelope.storeBindingID
  REQUIRE preview.storeGeneration == envelope.storeGeneration
  REQUIRE clock.now >= preview.issuedAt
  REQUIRE clock.now < preview.expiresAt
  recomputed = SHA256(canonicalEncode(
    domain = "DownTimedOperationalPreview/v1",
    immutableWhitelistedFields = preview excluding [
      signature,
      signedPayloadDigest,
      storageMetadata,
      accessTimestamps
    ]
  ))
  REQUIRE constantTimeEqual(recomputed, preview.signedPayloadDigest)
  REQUIRE previewSigner.verify(preview.signature, preview.signedPayloadDigest)
  RETURN verified
END

FUNCTION cloudAndAdapterOutbox(events)
  events = asArray(events)
  cloud = cloudOutbox(
    events.filter(classifyEventScope == canonicalSyncable)
      .filter(isPrivateCloudSyncable)
  )
  adapters = []
  FOR adapter IN connectedAdapters
    adapters += adapter.outboxFor(
      events.filter(classifyEventScope == canonicalSyncable)
        .filter(adapter.supports)
    )
  RETURN cloud + adapters
END

FUNCTION cloudAndDeferredTerminalAdapterOutbox(events)
  events = asArray(events)
  terminalCandidates = events.filter(isSessionTerminalCandidateOrDependentFill)
  ordinary = events - terminalCandidates - events.filter(isTerminalLogRequest)
  work = cloudOutbox(
    events.filter(classifyEventScope == canonicalSyncable)
      .filter(isPrivateCloudSyncable)
  )
  FOR adapter IN connectedAdapters
    work += adapter.outboxFor(
      ordinary.filter(classifyEventScope == canonicalSyncable)
        .filter(adapter.supports)
    )
    work += adapter.prepareBlockedTerminalIntents(
      terminalCandidates.filter(adapter.supports),
      dependency = SessionTerminalGenerationFinalized(
        terminalCandidates.oneSessionID,
        terminalCandidates.oneLifecycleBaseRevision
      ),
      initialState = blockedAwaitingTerminalGeneration
    )
  work += durableTerminalGenerationResolverJob(
    terminalCandidates.oneSessionID,
    terminalCandidates.oneLifecycleBaseRevision,
    expectedCloudWriteGeneration = cloudBindingStore
      .activeForCurrentStore()?.writeGeneration
  )
  RETURN work
END
```

Rules:

- `occurredAt` is when the real-world activity happened.
- `recordedAt` is when DownTimed learned about it.
- Dates without time use `LocalDate`, not UTC midnight.
- Money uses decimal minor units plus ISO 4217 currency.
- Every command is safe to retry with the same idempotency key.
- All writes below mean one local atomic transaction unless stated otherwise.
- `cloudAndAdapterOutbox` is policy-filtered. It never sends notes, private
  attachments, unsupported fields, or unrelated semantic events merely because
  an adapter is connected.
- Event constructors shown without an explicit `eventID` are shorthand. Before
  commit, `EventFactory.finalize` must derive stable UUIDv5-style IDs from the
  reserved operation ID plus event kind, stable target, and explicit semantic
  child key; assign causal sequence and declared EventScope; and reject
  ambiguous or duplicate keys. Result serialization rejects Keychain refs,
  capability URLs, bearer material, and other reusable secrets; device work may
  return only opaque local receipt IDs and a claim/repair state.

```text
ScenePresentationState {
  sceneSessionID: UUID
  accountNamespaceHash: SHA256?
  storeBindingDigest: SHA256?
  navigationPathStableIDs: [TypedStableID]
  selectionStableIDs: [TypedStableID]
  searchAndFilterState: NoncanonicalQueryState
  inspectorAndSheetState: NoncanonicalPresentationState
  scrollAnchors: [SurfaceKey: StableID]
  draftRefs: [DeviceLocalDraftRef]
}

FUNCTION restoreScenePresentation(sceneState)
  REQUIRE sceneState contains no canonical payload, event, outbox item,
    credential, provider cursor, or merge base
  active = storeCoordinator.activeBinding()
  IF sceneState account/store digest does not match active
    discard navigation/selection/drafts and return safe root for this scene
  resolvedPath = []
  FOR typedID IN sceneState.navigationPathStableIDs in order
    IF repository.resolveActiveOrExplicitTombstone(typedID) exists
      resolvedPath += typedID
    ELSE
      stop at nearest valid ancestor and record a scene-only stale-route notice
  selection = sceneState.selectionStableIDs.filter(repository currently resolves)
  drafts = draftStore.filterExactSceneOwnerAndCurrentBaseRevision(
    sceneState.sceneSessionID,
    sceneState.draftRefs
  )
  RETURN restored noncanonical scene state
END
```

Multiple windows share one command gateway and repository. Restoring a scene
never creates an entity, replays a command, rebinds an outbox/job, or treats a
stale draft as canonical truth.

## Repository boundary

### `PS-TXN-001` — Execute an idempotent domain command

```text
FUNCTION reserveCommandPreflight(envelope) -> ReservationResult
  VALIDATE envelope.idempotencyKey is nonempty
  VALIDATE envelope.commandDigest matches canonical command type and payload
  activeBinding = storeCoordinator.activeBinding()
  REQUIRE activeBinding.accountNamespace == envelope.accountNamespace
  REQUIRE activeBinding.id == envelope.storeBindingID
  REQUIRE activeBinding.generation == envelope.storeGeneration
  reservation = operationLedger.reserveOrLoad(
    accountNamespace = envelope.accountNamespace,
    storeBindingID = envelope.storeBindingID,
    storeGeneration = envelope.storeGeneration,
    idempotencyKey = envelope.idempotencyKey,
    operationID = envelope.operationID,
    commandDigest = envelope.commandDigest,
    lease = preflightLease
  )
  IF reservation.commandDigest != envelope.commandDigest
    RETURN Failure(Conflict(
      reservation.operationID,
      "idempotency key was reused for a different command"
    ))
  IF reservation.status == committed
    RETURN committed(deserialize(reservation.result))
  IF reservation.status == executing AND reservation.leaseOwner != thisProcess
    IF reservation.lease is still valid
      RETURN Failure(Conflict(reservation.operationID, "preflight in progress"))
  reservation = operationLedger.claimPreflightLease(
    reservation,
    allowExpiredOrRetryable = true
  )
  RETURN reserved(
    envelope.withOperationID(reservation.operationID)
      .withPreflightReservation(reservation)
  )
END

FUNCTION executeCommand<T>(envelope, commandBody) -> Result<T>
  VALIDATE envelope.idempotencyKey is nonempty
  VALIDATE envelope.commandDigest matches canonical command type and payload
  IF envelope.preflightReservation exists
    reservation = operationLedger.requireMatchingReservation(
      envelope.preflightReservation,
      envelope.accountNamespace,
      envelope.storeBindingID,
      envelope.storeGeneration,
      envelope.idempotencyKey,
      envelope.commandDigest
    )
  ELSE
    preflight = reserveCommandPreflight(envelope)
    IF preflight is Failure RETURN preflight
    IF preflight is committed RETURN Success(preflight.result)
    envelope = preflight.reservedEnvelope
    reservation = envelope.preflightReservation

  IF reservation.commandDigest != envelope.commandDigest
    RETURN Failure(Conflict(
      reservation.operationID,
      "idempotency key was reused for a different command"
    ))
  envelope = envelope.withOperationID(reservation.operationID)
  REQUIRE reservation.accountNamespace == envelope.accountNamespace
  REQUIRE reservation.storeBindingID == envelope.storeBindingID
  REQUIRE reservation.storeGeneration == envelope.storeGeneration

  IF reservation.status == committed
    RETURN deserialize(reservation.result)
  IF reservation.status == executing AND reservation.leaseOwner != thisProcess
    IF reservation.lease is still valid
      RETURN Failure(Conflict(reservation.operationID, "wait or inspect operation"))
  IF reservation.status == failed AND reservation.failure.retryable == false
    RETURN Failure(reservation.failure)

  attempt = operationLedger.claimReservation(
    reservation,
    allowExpiredOrRetryable = true
  )
  privateCloudCommandPermission = acquirePrivateCloudCommandPermission()
  INSTALL a task-local commandExecutionContext bound to this operation and
    privateCloudCommandPermission; every nested cloudOutbox helper reads this
    context, so existing command signatures cannot omit or substitute the lease
  DEFER clear the task-local context and release any held permission fence

  TRY
    RETURN store.transaction {
      activeBinding = storeCoordinator.activeBinding()
      REQUIRE activeBinding.accountNamespace == envelope.accountNamespace
      REQUIRE activeBinding.id == envelope.storeBindingID
      REQUIRE activeBinding.generation == envelope.storeGeneration
      operationLedger.requireLease(attempt)
      outcome = commandBody()
      IF outcome is Failure
        RAISE CommandRejected(outcome.error)

      result, events, outboxItems = outcome
      events = EventFactory.finalize(
        events,
        reservedOperationID = envelope.operationID,
        REQUIRE stable semantic child key for every event in a multi-event command,
        REQUIRE deterministic order and unique immutable payload digest,
        REQUIRE compile-time-declared EventScope for every event kind
      )
      outboxItems = OutboxFactory.finalize(
        outboxItems,
        finalizedEvents = events,
        reservedOperationID = envelope.operationID,
        REQUIRE every privateCloud item matches the task-local command
          permission and intent generation; localOnly admits none,
          reconciliationPending admits only exact-plan BarrierPausedCloudIntent,
          and enabled admits only ordinary exact-generation cloud work,
        defaultBindingScope = accountStore(
          envelope.accountNamespace,
          envelope.storeBindingID,
          envelope.storeGeneration
        ),
        REQUIRE an explicit deviceGlobal scope only for a compile-time
          whitelisted job kind that cannot read canonical account data
      )

      FOR event IN events
        scope = classifyEventScope(event)
        scopedLedger = eventLedger.forScope(scope)
        existingEvent = scopedLedger.find(event.eventID)
        IF existingEvent exists
          IF digest(existingEvent.immutablePayload)
              != digest(event.immutablePayload)
            RAISE SameIDDifferentImmutablePayload(existingEvent, event)
          CONTINUE
        scopedLedger.append(event)
        projectionEngine.apply(event)

      FOR item IN outboxItems
        outbox.enqueueIfAbsent(item)

      operationLedger.commit(
        envelope.operationID,
        accountNamespace = envelope.accountNamespace,
        storeBindingID = envelope.storeBindingID,
        storeGeneration = envelope.storeGeneration,
        result = serializeWithScopeAndSecretPolicy(result)
      )
      RETURN Success(result)
    }
  CATCH SameIDDifferentImmutablePayload error
    quarantineStore.record(
      error.eventID,
      error.existingPayload,
      error.proposedPayload,
      inSeparateOperationalTransaction = true
    )
    failure = Corruption("DomainEvent", error.eventID, exportAndRepair)
    operationLedger.recordFailedAttemptIfLeaseOwner(
      attempt,
      failure,
      inSeparateOperationalTransaction = true
    )
    RETURN Failure(failure)
  CATCH error
    failure = classify(error)
    operationLedger.recordFailedAttemptIfLeaseOwner(
      attempt,
      failure,
      inSeparateOperationalTransaction = true
    )
    RETURN Failure(failure)
END
```

Any function that reserves preflight and then performs bounded staging or
network/file preparation before `executeCommand` must catch preparation errors,
classify them, call `operationLedger.recordFailedAttemptIfLeaseOwner` in the
separate operational ledger, checkpoint any device-level reservation, and then
run owner-scoped cleanup. It may not leave a live lease as its error signal.

Postconditions:

- the event, current projection, and required outbox work commit together;
- a crash after commit can only replay the stored result;
- a crash before commit leaves no partial domain write and an expired
  `executing` lease can be recovered without creating a second logical result;
- remote acknowledgement is never required for local success;
- every outbox/background item created by a command inherits its exact account
  namespace, store binding ID, and store generation unless its compile-time
  kind is explicitly `deviceGlobal`; a later active-store change quarantines
  rather than implicitly rebinding that work.

### `PS-STORE-OP-001` — Lease destructive and file-backed operations

```text
CONTRACT storeOperationLedger.reserveOrLoad(...)
  ATOMICALLY create-or-load by the unique tuple (kind, account namespace,
    source store binding ID/generation, idempotency key); the first caller's
    operation ID becomes canonical for every retry. Verify every immutable
    command/preview/destination field and claim a renewable owner lease before
    returning a mutable reservation
  IF the same operation ID or idempotency key names different immutable input
    QUARANTINE the mismatch and return Corruption; never reuse its artifacts
  IF another unexpired owner holds the lease
    RETURN Conflict(persisted(operationID), "wait or inspect operation")
  IF the prior lease expired
    allow takeover only after validating owned artifacts/checkpoints and the
    active account/store binding required by the next phase
  IF status is terminal
    RETURN its exact committed, rolledBack, cancelled, or terminal-failure
    outcome without claiming a new execution lease
  REQUIRE every checkpoint, publication, switch, failure, and cleanup mutation
    names the current lease owner and expected prior state
  REQUIRE long streaming/network phases renew before and after each bounded
    page; lease loss stops work before another external or destructive effect
  RELEASE on a durable pause/terminal state; a crash relies on expiry and
    artifact validation, never two simultaneous owners
  RETURN reservation with monotonic fencingToken and leaseExpiry; every helper
    below that receives `reservation` implicitly receives and compares both;
    the caller continues with reservation.operationID, not a fresh retry ID
  INSTALL a scope guard: any validation rejection, thrown error, or ordinary
    return that has not durably handed off/terminated records only an
    owner-conditional safe failure/checkpoint and releases the lease; a process
    crash alone waits for lease expiry
END
```

Calls below treat an unavailable lease as the retryable `Conflict` above.
`markFailedIfLeaseOwner` and all `attach/mark/switch` operations are conditional
compare-and-set transitions; they cannot overwrite a checkpoint written by a
takeover worker. Streaming helpers renew this lease at each bounded page and
immediately before/after atomic publication or binding changes.

### `PS-STORE-MIGRATION-001` — Migrate tracker V1 to V2

```text
FUNCTION migrateTrackerSchemaV1ToV2(v1Store)
  REQUIRE caller holds the exclusive migration fence and a verified V1 backup
  RETURN isolatedMigrationTransaction {
    FOR session IN v1Store.trackingSessions.stableIDOrder
      session.progressProjectionRevision = 0
      session.progressProjectionDigest = bytesFromHex(
        "b507ed3e2ff8baf0142fb25591bbfbefb92e0215b8d7904d31aa85862dc68ea9"
      )

    FOR operation IN v1Store.successfulStartOperations.stableIDOrder
      session = v1Store.requireSession(operation.receiptSessionID)
      REQUIRE operation.id == session.id
      lifecycleEventID = SessionLifecycleEventID(rawValue: operation.id)
      INSERT exactly one backfilled Start SessionLifecycleEvent(
        eventID = lifecycleEventID,
        sessionID = session.id,
        kind = start,
        fromState = none,
        toState = active,
        baseLifecycleRevision = none,
        resultingLifecycleRevision = 0,
        progressBasis = ProgressProjectionBasis.emptyV1,
        occurredAt = session.startDate,
        recordedAt = operation.receiptCommittedAt,
        source = .app
      )

    REQUIRE no Pause, Resume, progress, LogEvent, or OutboxEntry was synthesized
    REQUIRE every V1 stable ID, revision, command payload, outcome, and receipt
      is preserved losslessly
    VERIFY migrated counts, references, operation replay, lifecycle-event
      uniqueness, and empty-progress digest fixture
    MARK schema TrackerSchemaV2 only in this transaction
  }
END
```

Migration is forward-only and repeat-safe. Failure or interruption restores or
retains the verified V1 recovery source and returns typed migration recovery;
bootstrap never opens a fresh empty V2 store in its place.

### `PS-STORE-MIGRATION-002` — Migrate tracker V2 to V3

```text
FUNCTION migrateTrackerSchemaV2ToV3(v2Store)
  REQUIRE caller holds the exclusive migration fence and a verified V2 backup
  RETURN isolatedMigrationTransaction {
    FOR logEvent IN v2Store.logEvents.stableIDOrder
      logEvent.occurrence = LogOccurrence.instant(logEvent.occurredAt)
      logEvent.source = .app // the only source supported by tracker V2
      PRESERVE logEvent.id, itemID, recordedAt, and every other field

    FOR operation IN v2Store.quickLogOperations.stableIDOrder
      operation.command.occurrence =
        LogOccurrence.instant(operation.command.occurredAt)
      operation.command.source = .app // the only source supported by tracker V2
      PRESERVE operation command ID, payload identity, outcome, failure,
        receipt, committedAt, and replay behavior exactly

    REQUIRE no timezone was inferred and no timestamp was rounded or shifted
    REQUIRE no LocalDate, LogEvent, lifecycle event, or OutboxEntry was invented
    VERIFY migrated counts, references, exact command replay, and occurrence
      discriminator/payload consistency
    MARK schema TrackerSchemaV3 only in this transaction
  }
END
```

The V3 representation is closed: `instant(Instant)` and
`localDate(LocalDate, selectedIn: TimeZoneID)` are the only valid occurrence
forms. A row with both or neither payload is corrupt and enters verified
recovery. Migration is repeat-safe and never guesses which historical instants
were originally intended as dates.

### `PS-BOOT-001` — Launch and determine readiness

```text
FUNCTION bootstrapApplication()
  IF platformDataProtection.protectedDataAvailable == false
    SET readiness.protectedDataUnavailable(
      localDataState = unopenedAndUnknown,
      cloudState = notQueried,
      migrationState = notInspected,
      allowedUI = privacySafeLaunchShellWithRetry
    )
    REGISTER one onProtectedDataAvailable wake for bootstrapApplication
    DO NOT open/checksum/migrate the store, inspect Keychain, infer an empty or
      corrupt library, query/bind iCloud, run jobs, or publish system projections
    RETURN

  OPEN local store read-only
  VERIFY store checksum and schema metadata

  IF migration required
    CREATE verified pre-migration backup
    IF schema path begins at TrackerSchemaV1
      RUN migrateTrackerSchemaV1ToV2(store)
      RUN migrateTrackerSchemaV2ToV3(store)
    ELSE IF schema path is TrackerSchemaV2 -> TrackerSchemaV3
      RUN migrateTrackerSchemaV2ToV3(store)
    ELSE
      RUN declared migration in isolated transaction
    VERIFY entity counts, foreign references, and event projection
    IF verification fails
      RESTORE pre-migration backup
      RETURN readiness.migrationBlocked(recoveryExportAvailable = true)

  OPEN local store read-write
  REQUIRE platformDataProtection.protectedDataAvailable; if it became unavailable,
    close handles and return the same nonfailure protectedDataUnavailable state

  syncPreference = privateCloudSyncPreferencePort.loadEffectivePreference()
  MATCH syncPreference
    awaitingDisclosure:
      SET readiness.localOnboarding(
        localDataUsable = true,
        cloudState = notQueried,
        disclosedDefaultSelection = enabled,
        explicitOptOutAvailable = true
      )
      START local UI; DO NOT query the iCloud account, bind, hydrate, pull,
        look up a cloud receipt, or send
      RETURN
    optedOut:
      SET readiness.localOnly(
        reason = explicitPrivateCloudOptOut,
        pausedPreOptOutWork = outbox.privateCloudPausedSummary()
      )
      START local UI; DO NOT query the iCloud account, bind, hydrate, pull,
        look up a cloud receipt, or send
      RETURN
    enabled:
      CONTINUE

  replicationPermission = acquirePrivateCloudReplicationPermission()
  IF replicationPermission is paused by reconciliationRequired barrier
    SET readiness.reenableReconciliationRequired(
      localDataUsable = true,
      ordinaryReplicationBlocked = true,
      exactPlanAndIntentGeneration = replicationPermission.barrier
    )
    SCHEDULE reconcilePrivateCloudReEnable(replicationPermission.barrier.planID)
    RETURN without an ordinary cloud query, pull, or send
  REQUIRE replicationPermission is enabledLease; otherwise restart preference
    resolution without a cloud query
  DEFER replicationPermission.release()
  account = cloudAccountProvider.currentAccount()

  IF account unavailable
    SET readiness.localOnly(reason = account.reason)
    START local UI without an empty-cloud onboarding assumption
    RETURN

  localNamespace = store.accountNamespace
  IF localNamespace is absent
    inventory = cloudAccountProvider.inventory(account.namespace)
    IF inventory is unknown
      SET readiness.awaitingBinding(
        localDataUsable = true,
        cloudUploadDisabled = true
      )
      RETURN
    IF store.hasCanonicalUserData == false
      BIND empty store to account.namespace
    ELSE
      SET readiness.unboundLocalDataNeedsChoice(
        cloudInventory = inventory.empty | inventory.nonempty,
        choices = [
          keepLocalUnbound,
          reviewedSeedUsingBackupOrImport,
          createEmptyAccountBoundStore,
          exportThenOpenExistingCloudStore
        ]
      )
      REQUIRE explicit choice; NEVER silently bind, upload, or merge
      RETURN

  IF localNamespace != account.namespace
    QUARANTINE local store
    SET readiness.accountChanged(
      localNamespace,
      account.namespace,
      choices = [
        exportLocal,
        switchBack,
        createEmptySeparateLocalStore,
        reviewedSeedUsingBackupOrImport
      ]
    )
    RETURN

  START cloud hydration without blocking local reads
  IF cloud inventory is unknown
    SHOW hydrating state; DO NOT show "empty library"
  ON first consistent snapshot
    SET readiness.ready(lastSync, pendingCount)
  ON retryable failure
    SET readiness.degraded(localEditsAllowed = true)
END
```

### `PS-CLOUD-PREFERENCE-001` — Resolve, opt out, and explicitly re-enable

`privateCloudSyncPreferencePort` is device-local under
`DEC-SYNC-OPTOUT-001`. Every private-cloud replication entry point acquires its
permission fence before an account query, binding, hydration, pull,
deterministic receipt lookup, or send. Another device keeps its own preference.
Manual export and separately confirmed cloud-data erase are not replication and
use their own authorization contracts.

```text
FUNCTION resolveInitialPrivateCloudPreference(choice)
  ACQUIRE privateCloudReplicationPermissionFence exclusively
  current = privateCloudSyncPreferencePort.loadEffectivePreference()
  REQUIRE current == awaitingDisclosure; otherwise RETURN AlreadyResolved
    without changing the stored choice

  next = IF choice == keepEnabled THEN enabled ELSE optedOut
  receipt = privateCloudSyncPreferencePort.commitResolvedPreference(
    expected = awaitingDisclosure,
    next,
    scope = deviceOnly,
    increment intentGeneration
  )
  IF next == optedOut
    MARK all existing private-cloud outbox entries pausedByIntent(receipt.generation)
  RELEASE fence
  RETURN receipt
END

FUNCTION changePrivateCloudSyncPreference(requested, confirmation)
  current = privateCloudSyncPreferencePort.loadEffectivePreference()
  REQUIRE current != awaitingDisclosure
  IF requested == current
    RETURN stable prior preference receipt with no new generation, preview,
      scheduling, or reconciliation attempt
  preview = buildPrivateCloudPreferencePreview(
    current,
    requested,
    activeBinding,
    pausedPreOptOutOutboxCount,
    responseUnknownCount,
    localOnlyChangeInterval
  )
  IF confirmation != exact preview RETURN no mutation

  ACQUIRE privateCloudReplicationPermissionFence exclusively
  RECHECK current preference, intent generation, binding, and preview digest
  IF requested == optedOut
    ATOMICALLY commit optedOut with next intent generation and mark every
      existing private-cloud outbox entry pausedByIntent
    CANCEL future replication scheduling; local commands remain writable
    // A request that completed before the exclusive fence may be remotely
    // accepted. Preserve its response-unknown evidence, but perform no receipt
    // lookup or other network action while opted out.
    RELEASE fence
    RETURN durable opt-out receipt and truthful paused/unknown counts

  REQUIRE requested == enabled
  REQUIRE confirmation explicitly accepts the reviewed reconciliation plan
    for paused pre-opt-out work, response-unknown operations, remote state, and
    local-only changes; never silently backfill the opt-out interval
  ATOMICALLY commit enabled with next intent generation and persist both the
    reviewed plan and a reconciliationRequired(planID, intentGeneration)
    barrier as a destination-specific SyncOperation
  RELEASE fence
  WAKE the reconciliation scheduler for planID
  // On resume, deterministic receipt adoption for response-unknown work is the
  // first permitted network action. Ordinary replication remains blocked until
  // those receipts, the exact account/store/cloud binding, remote state, and
  // reviewed local-only disposition have been reconciled and a completion
  // receipt clears the barrier.
  RETURN durable re-enable-pending-reconciliation receipt
END

JOB ensurePrivateCloudReconciliationScheduled()
  FOR barrier IN every durable reconciliationRequired barrier
    durableJobQueue.enqueueIfAbsent(
      stableJobID = hash("PrivateCloudReconciliation", barrier.planID),
      expectedPlanRevision = barrier.planRevision,
      expectedIntentGeneration = barrier.intentGeneration
    )
  // Launch, foreground, connectivity recovery, and periodic maintenance run
  // this scan. Post-commit wakeups are latency optimizations, never correctness.
END

FUNCTION acquirePrivateCloudCommandPermission()
  ACQUIRE privateCloudReplicationPermissionFence shared
  preference = privateCloudSyncPreferencePort.loadEffectivePreference()
  barrier = privateCloudReconciliationBarrierStore.current()
  IF preference != enabled
    RETURN localOnlyCommandLease(preference, fence) with no private-cloud intent;
      hold the shared fence through local commit so enable/opt-out cannot race
      this command across its intent boundary
  IF barrier exists
    REQUIRE barrier.intentGeneration == preference.intentGeneration
    RETURN reconciliationPendingCommandLease(
      barrier.planID,
      barrier.intentGeneration,
      fence
    )
  RETURN enabledCommandLease(preference.intentGeneration, fence)
END

FUNCTION acquirePrivateCloudReplicationPermission()
  ACQUIRE privateCloudReplicationPermissionFence shared
  preference = privateCloudSyncPreferencePort.loadEffectivePreference()
  barrier = privateCloudReconciliationBarrierStore.current()
  IF preference != enabled OR barrier exists
    RELEASE fence
    RETURN paused(preference, barrier) with no network action
  RETURN lease(intentGeneration, fence); caller must revalidate the generation
    immediately before each network boundary and release on every exit
END

JOB reconcilePrivateCloudReEnable(planID)
  LOOP
    ACQUIRE privateCloudReplicationPermissionFence shared
    REQUIRE effective preference == enabled
    barrier = privateCloudReconciliationBarrierStore.requireExact(planID)
    REQUIRE barrier.intentGeneration == effective intent generation
    // This restricted lease permits only the reviewed account/binding checks,
    // deterministic receipt adoption, bounded remote reads, and local
    // reconciliation named by the plan. It cannot send a new content mutation.
    restrictedLease = acquireExactReconciliationLease(barrier)
    targetHighWater = eventLedger.currentHighWaterForPrivateCloudCandidates()
    ADOPT response-unknown deterministic receipts before any other cloud action
    REVALIDATE exact account/store/cloud binding and reviewed remote inventory
    MATERIALIZE deterministic BarrierPausedCloudIntents for every reviewed
      private-cloud candidate in the local-only interval through targetHighWater
      that does not already have one
    FOR intent IN every BarrierPausedCloudIntent through targetHighWater
      MATCH reviewed exact-binding reconciliation outcome
        authenticated remote acceptance or exact verified match:
          ATTACH receipt/shadow and mark terminalVerified
        reviewed exclusion/future-only choice:
          ATTACH signed plan disposition and mark terminalExcluded
        reviewed upload required with no unresolved conflict:
          CREATE OR ADOPT deterministic exact account/store/cloud-generation
            OutboxEntry in blockedByReenableBarrier state
          MARK intent promotedPendingBarrier with that outbox ID
        conflict, unknown remote state, stale binding, or missing review:
          KEEP intent unreconciled and keep barrier
    APPLY the confirmed disposition to every pre-opt-out paused outbox entry:
      verified/excluded becomes terminal; resumable remains blocked by this
      barrier until its completion transaction
    CHECKPOINT exact reconciled event/intent high-water on the barrier
    RELEASE restricted lease and shared permission fence

    ACQUIRE privateCloudReplicationPermissionFence exclusively
    RECHECK exact enabled intent generation and barrier plan
    latestHighWater = eventLedger.currentHighWaterForPrivateCloudCandidates()
    IF any unresolved conflict or missing review remains
      CHECKPOINT blockedNeedsReview on exact barrier
      RELEASE exclusive fence
      RETURN blocked without clearing the barrier or scheduling a busy retry
    IF latestHighWater exceeds reconciled high-water OR any response-unknown,
        unreviewed local-only delta, or unreconciled BarrierPausedCloudIntent
        remains
      RELEASE exclusive fence
      CONTINUE
    ATOMICALLY persist reconciliation completion receipt at latestHighWater,
      transition every exact promoted/paused outbox selected for resume from
      blockedByReenableBarrier to runnable pending, mark its source intent
      terminalPromoted, and clear exact barrier
    RELEASE exclusive fence
    BREAK
  END LOOP
  WAKE ordinary replication scheduler
END

FUNCTION retryPrivateCloudReconciliation(planID)
  REQUIRE effective preference == enabled
  REQUIRE exact reconciliationRequired barrier still exists
  REQUIRE barrier state is retryable, not blockedNeedsReview
  WAKE ensurePrivateCloudReconciliationScheduled() idempotently
  RETURN stable retry receipt; do not change preference or intent generation
END

FUNCTION revisePrivateCloudReconciliationPlan(
  commandEnvelope,
  planID,
  proposedResolutions,
  confirmation
)
  commandDigest = digest(
    "DownTimed.PrivateCloudReconciliationRevision.v1",
    planID,
    confirmation.expectedPlanRevision,
    canonical proposedResolutions,
    confirmation.signedPreviewDigest
  )
  reservation = operationLedger.reserveOrLoad(
    commandEnvelope.idempotencyKey,
    commandEnvelope.accountNamespace,
    commandEnvelope.storeBindingID,
    commandEnvelope.storeGeneration,
    commandDigest
  )
  IF reservation account/store tuple != commandEnvelope exact tuple
    RETURN Conflict(crossAccountOrStoreIdempotencyReplay)
  IF reservation.commandDigest != commandDigest
    RETURN Conflict(idempotencyKeyReusedWithDifferentRevision)
  IF reservation.status == committed
    RETURN deserialize(reservation.result)  // response-loss adoption precedes state checks
  reservation = operationLedger.claimReservation(
    reservation,
    allowExpiredOrRetryable = true
  )
  INSTALL a reservation scope guard: unless the atomic transaction commits the
    result, every rejection/error owner-conditionally records a safe retryable
    or terminal failure and releases only this lease

  barrier = privateCloudReconciliationBarrierStore.requireExact(planID)
  REQUIRE effective preference == enabled
  REQUIRE barrier.state == blockedNeedsReview
  preview = buildReconciliationRevisionPreview(
    barrier.planRevision,
    barrier.intentGeneration,
    exact unresolved conflict IDs and evidence digests,
    proposedResolutions,
    current private-cloud candidate high-water
  )
  IF confirmation != exact signed preview
    RELEASE reservation as cancelled/no-mutation
    RETURN no mutation

  ACQUIRE privateCloudReplicationPermissionFence exclusively
  DEFER release exclusive fence on every success, rejection, thrown error,
    stale preview, atomic-write failure, or ordinary return
  RECHECK exact enabled intent generation, barrier/plan revision, every conflict
    evidence digest, proposed resolution authority, and preview high-water
  TRANSACTION
    append immutable resolution receipts, CAS the barrier to the next plan
      revision in reconciliationRequired state, preserve all prior
      receipts/intents, and commit the operation-ledger result receipt under the
      same command digest; never overwrite or silently widen the reviewed plan
  COMMIT
  WAKE ensurePrivateCloudReconciliationScheduled() idempotently
  RETURN the durable operation-ledger plan-revision receipt
END
```

### `PS-QUERY-001` — Page local projections

```text
FUNCTION queryLibrary(filter, sort, cursor, pageSize) -> Page<LibraryCard>
  REQUIRE 1 <= pageSize <= 200
  compiledPredicate = queryCompiler.compile(filter)
  RETURN projectionStore.fetchPage(
    predicate = compiledPredicate,
    sort = deterministic(sort, tieBreaker = stableID),
    after = cursor,
    limit = pageSize
  )
END

FUNCTION searchLibraryAndProviders(query, scope, localCursor, providerCursor?, action)
  IF action == cancel RETURN no mutation and restore invoking focus
  readiness = searchProjectionStore.readinessFor(active account/store binding)
  IF readiness != ready
    IF action == manualCapture RETURN safe manual draft with query preserved
    IF action != rebuildIndex RETURN LocalIndexUnavailable(rebuild, manual, cancel)
    repair = backgroundJobs.enqueueIfAbsent(
      deterministic key = hash("search-index-rebuild", account/store/revision),
      bounded pages/checkpoint, current store fencing token
    )
    RETURN IndexRebuildPending(repair.id, preserved query)
  local = queryLibrary(query/scope, deterministic relevance, localCursor, pageSize)
  IF network unavailable OR provider discovery disabled
    RETURN local plus labeled providerUnavailable; manual capture remains available
  TRY
    provider = providerSearch.fetchBoundedPage(
      query/scope,
      cursor = providerCursor,
      limit <= providerPolicy.maxPageSize,
      provenance and retry-after policy
    )
    RETURN local plus provider candidates kept visually/semantically distinct
  CATCH provider failure AS error
    choices = [continueWithLocal, manualCapture, cancel]
    IF error is retryable
      PREPEND boundedRetryAfterHint(error.retryAfter, maxAttempts) to choices
    RETURN local plus labeled ProviderFailure(error.safeCategory, choices)
    // A terminal authentication, policy, malformed-response, or other permanent
    // provider failure never escapes over already-computed local results. Retry
    // is offered only for a classified retryable failure and always reuses the
    // same query/scope/cursor without discarding local results.
END
```

No list, Logbook, queue, or Planner surface may load an unbounded collection.

## Stable identity and metadata

### `PS-IDENTITY-001` — Resolve a catalog candidate

```text
FUNCTION resolveIdentity(candidate) -> IdentityResolution
  claims = normalizeClaims(candidate.externalClaims)

  exact = identityStore.findActiveClaims(
    provider = claims.provider,
    namespace = claims.namespace,
    entityKind = claims.entityKind,
    region = claims.region,
    value = claims.value
  )

  IF exact has one canonical record
    RETURN existing(exact.canonicalID, confidence = 1.0)

  IF exact maps to multiple canonical records
    RETURN needsReview(reason = corruptedOrSplitClaim, exact.records)

  scored = candidateMatcher.score(
    candidate,
    candidates = contentStore.search(
      normalizedTitle = candidate.title,
      creator = candidate.creator,
      releaseDate = candidate.releaseDate,
      edition = candidate.edition,
      platform = candidate.platform,
      duration = candidate.duration
    )
  )

  IF scored.best >= policy.autoLinkThreshold
     AND scored.marginFromSecond >= policy.minimumMargin
     AND candidate.isManual == false
    RETURN existing(scored.best.id, scored.best.score)

  IF scored.best >= policy.reviewThreshold
    RETURN needsReview(scored.topCandidates)

  RETURN createNew()
END
```

Never auto-merge manual items solely by normalized title. An ISBN identifies
an edition, not every edition of a work. Podcast GUIDs are feed-scoped.

### `PS-IDENTITY-002` — Merge and undo identities

```text
FUNCTION mergeContentRecords(canonicalID, aliasIDs, envelope)
  RETURN executeCommand(envelope) {
    REQUIRE canonicalID not in aliasIDs
    REQUIRE all records have compatible entity kinds

    writeSet = planReferenceRewrite(canonicalID, aliasIDs)
    conflicts = detectUserOverrideConflicts(writeSet)
    IF conflicts not empty
      conflictPreview = buildDeterministicIdentityConflictPreview(
        canonicalID,
        aliasIDs,
        conflicts,
        referencedRevisions = writeSet.revisions
      )  // pure value; does not claim a persisted conflict ID
      RETURN Failure(Conflict(
        inlinePreview(
          kind = identityMerge,
          immutableDigest = digest(conflictPreview),
          safeSummary = conflictPreview
        ),
        recovery = "review each conflicting override"
      ))

    mergeID = UUID()
    beforeImages = captureBeforeImages(writeSet)
    applyReferenceRewrite(writeSet)
    createAliases(aliasIDs -> canonicalID)
    retireDuplicateIdentityClaims(aliasIDs)

    event = IdentityMerged(
      eventID = deterministicEventID(envelope.operationID),
      mergeID,
      canonicalID,
      aliasIDs,
      beforeImagesDigest = digest(beforeImages)
    )
    RETURN mergeID, [event], cloudOutbox(event)
  }
END

FUNCTION undoIdentityMerge(mergeID, envelope)
  RETURN executeCommand(envelope) {
    merge = loadMergeTransaction(mergeID)
    REQUIRE no irreversible purge references merge.aliases
    reversePlan = createReversePlanPreservingLaterEdits(merge)
    APPLY reversePlan
    event = IdentityMergeUndone(...)
    RETURN reversePlan.resultIDs, [event], cloudOutbox(event)
  }
END
```

An identity merge conflict returned from inside `executeCommand` is a pure,
deterministic preview because the failed command transaction rolls back. If the
person makes explicit field decisions, a new merge command binds those
decisions and the preview's referenced revisions; only a successful command may
persist the resulting merge or a separate inspectable conflict record.

### `PS-METADATA-001` — Resolve field precedence

```text
FUNCTION effectiveField(contentID, fieldName, locale) -> FieldValue?
  override = userOverrideStore.active(contentID, fieldName)
  IF override exists
    RETURN override.value with provenance(user)

  authored = canonicalAuthoredFieldStore.active(contentID, fieldName)
  IF authored exists
    RETURN authored.value with provenance(authored.sourceOperation)

  imported = acceptedImportFieldStore.active(contentID, fieldName)
  IF imported exists
    RETURN imported.value with provenance(
      imported.artifactID,
      imported.sourceRowID,
      imported.adapterVersion,
      imported.reviewDecisionID
    )

  snapshots = providerStore.displayableSnapshots(contentID, fieldName, locale)
    .filter(cacheAndLicensePolicyAllowsDisplay)
  preferred = providerPolicy.preferredCurrent(snapshots, fieldName, locale)
  IF preferred exists
    RETURN preferred.value with provenance(preferred.provider, preferred.fetchedAt)

  fallback = providerPolicy.lastKnownDisplayable(snapshots, fieldName, locale)
  IF fallback exists
    RETURN fallback.value with provenance(
      fallback.provider,
      fallback.fetchedAt,
      state = lastKnown
    )

  RETURN none with provenance(unknown)
END

FUNCTION refreshProviderMetadata(contentID, providerPayload, envelope)
  providerEnvelope = envelope.withSource(provider(providerPayload.providerID))
  RETURN executeCommand(providerEnvelope) {
    snapshot = validateAndCreateImmutableProviderSnapshot(providerPayload)
    event = ProviderSnapshotStored(
      contentID,
      snapshot.id,
      payloadDigest = snapshot.rawProvenanceHash,
      affectedFields = snapshot.fieldKeys
    )
    RETURN recomputedAffectedFields,
      [event],
      []
  }
END

FUNCTION setUserOverride(contentID, fieldName, typedValue, envelope)
  RETURN executeCommand(envelope) {
    VALIDATE typedValue against field schema
    event = UserOverrideSet(contentID, fieldName, typedValue)
    RETURN effectiveFieldApplying(event), [event], cloudOutbox(event)
  }
END

FUNCTION resetFieldToProvider(contentID, fieldName, envelope)
  RETURN executeCommand(envelope) {
    override = userOverrideStore.requireActive(contentID, fieldName)
    event = UserOverrideCleared(
      override.id,
      priorValueDigest = digest(override.value)
    )
    RETURN effectiveFieldApplying(event), [event], cloudOutbox(event)
  }
END
```

Provider refresh invalidates only affected projections and Smart Lists. It
never writes into `UserOverride`; reset is an auditable user command.

## Capture, Pile, and organization

### `PS-CAPTURE-001` — Search or manual capture

```text
FUNCTION prepareShareExtensionCapture(extensionInput, sourceApplicationAuditToken)
  REQUIRE platformDataProtection.protectedDataAvailable
  VALIDATE a bounded allowlist of URL/text/image/file representations, total
    bytes, item count, MIME/UTType, filename, archive/path, and metadata limits
  sanitized = shareSanitizer.copyIntoProtectedAppGroupTemporary(
    extensionInput,
    stripUnneededMetadata = true,
    neverFollowSymlinkOrSecurityScopedPathAfterCopy = true
  )
  stagingID = UUID()
  ownerNonce = randomNonce()
  receipt = AppGroupShareCapture(
    stagingID,
    state = prepared,
    payloadDigest = SHA256(sanitized.bytesAndSafeStructure),
    safeSourceApplicationDigest = hash(sourceApplicationAuditToken),
    ownerNonceDigest = hash(ownerNonce),
    createdAt = clock.now,
    expiresAt = clock.now + sharePreparationTTL,
    canonicalOperationID = none
  )
  APP-GROUP ATOMIC RENAME sanitized and receipt together; fsync directory
  RETURN opaque deep link containing stagingID + ownerNonce, never payload bytes
END

FUNCTION claimPreparedShareCapture(stagingID, ownerNonce, envelope)
  REQUIRE platformDataProtection.protectedDataAvailable
  prepared = appGroupShareLedger.require(stagingID, state = prepared)
  REQUIRE clock.now < prepared.expiresAt
  REQUIRE constantTimeEqual(hash(ownerNonce), prepared.ownerNonceDigest)
  REQUIRE appGroupShareLedger.reopenAndVerifyDigest(prepared)
  claimedPayload = shareSanitizer.copyIntoProtectedAppSandbox(
    prepared.payload,
    ownerOperationID = envelope.operationID
  )
  claimed = appGroupShareLedger.compareAndSet(
    stagingID,
    expectedState = prepared,
    nextState = claimed,
    ownerOperationID = envelope.operationID,
    ownerLeaseFence = monotonicFence(),
    accountNamespaceHash = stableAccountNamespaceHash(envelope.accountNamespace),
    storeBindingDigest = hash(envelope.storeBindingID),
    storeGeneration = envelope.storeGeneration,
    claimedPayloadDigest = SHA256(claimedPayload),
    expiry = clock.now + shareClaimTTL
  )
  RETURN claimed device-local receipt and parsed capture draft; no canonical write
END

FUNCTION completeClaimedShareCapture(stagingID, request, envelope)
  claimed = appGroupShareLedger.requireExactClaimOwner(
    stagingID,
    envelope.operationID,
    active account/store binding,
    current ownerLeaseFence
  )
  REQUIRE request was derived from claimed.claimedPayloadDigest
  result = captureItem(request.withSource(shareExtension), envelope)
  IF result is Success
    REQUIRE operationLedger has the exact committed operation/result digest
    appGroupShareLedger.compareAndSetOwned(
      claimed,
      expectedState = claimed,
      nextState = committed,
      canonicalResultDigest = digest(result),
      thenDeletePayloadBytes = true
    )
  RETURN result
END

FUNCTION cancelOrExpireShareCapture(stagingID, expectedOwnerOperationID?)
  current = appGroupShareLedger.require(stagingID)
  MATCH current.state
    prepared:
      IF explicit cancel by nonce owner THEN CAS prepared -> cancelled
      ELSE IF clock.now >= current.expiresAt THEN CAS prepared -> expired
    claimed:
      REQUIRE expectedOwnerOperationID == current.ownerOperationID
      IF operationLedger has exact committed result
        CAS claimed -> committed and delete payload; cancellation loses
      ELSE IF explicit cancel while owner lease is current
        CAS claimed -> cancelled and delete payload
      ELSE IF owner lease expired AND complete operation-receipt absence is proven
        CAS claimed -> expired and delete payload
    committed | cancelled | expired:
      RETURN exact terminal receipt
  NEVER delete a payload owned by another live claim or interpret missing bytes
    as committed/cancelled
END

FUNCTION captureItem(request, envelope) -> Result<CaptureResult>
  IF request.kind == rss
    followResult = followPodcast(
      request.rssURL,
      request.placement,
      envelope
    )
    RETURN followResult.map(toCaptureResult)

  identityPlan = none
  IF request.kind == catalogResult
    preliminary = resolveIdentity(request.candidate)
    IF preliminary.needsReview
      preview = identityReviewStore.getOrCreateSignedPreview(
        candidateDigest = digest(request.candidate),
        candidateIDsAndRevisions = preliminary.candidates.idsAndRevisions,
        accountNamespace = envelope.accountNamespace,
        storeBindingID = envelope.storeBindingID,
        storeGeneration = envelope.storeGeneration,
        issuedAt = clock.now,
        expiresAt = clock.now + identityReviewTTL
      )
      IF request.identityDecisionToken is absent
        RETURN Failure(Duplicate(preview.previewID, preliminary.candidates))
      decision = identityReviewStore.validateDecision(
        request.identityDecisionToken,
        preview,
        verifyOperationalPreview(preview, envelope)
      )
      IF decision == cancel
        RETURN Failure(Cancelled)
      identityPlan = decision  // merge(candidateID) or keepSeparate(reason)
    ELSE
      identityPlan = preliminary

  stagedArtwork = artworkService.stageAndValidate(
    request.artwork,
    protection = protectedTemporary,
    stripUnneededMetadata = true
  )
  quickLogInput =
    IF request.postCaptureAction is quickLog(input) THEN input ELSE none
  stagedQuickLogAssets = attachmentService.stageAndValidate(
    quickLogInput?.note?.attachments OR [],
    protection = protectedTemporary,
    stripUnneededMetadata = true
  )
  result = executeCommand(envelope) {
    VALIDATE request.placement is pile | list(id) | none
    VALIDATE request.postCaptureAction is none | startTracking(config) | quickLog(input)
    REQUIRE request.placement != none OR request.postCaptureAction != none
    VALIDATE category is enabled or explicitly chosen

    IF request.kind == catalogResult
      REQUIRE identityPlan.referencedCandidateRevisions still match,
        otherwise return identityReviewStale
      IF identityPlan is merge(candidateID)
        content = contentStore.require(candidateID)
      ELSE IF identityPlan is keepSeparate(reason)
        content = createSeparateContentRecord(
          request.candidate,
          relatedCandidates = identityPlan.previewCandidateIDs,
          separateReason = reason
        )
      ELSE
        content = getOrCreateContentRecord(identityPlan, request.candidate)
      saveProviderSnapshot(request.candidate)

    ELSE IF request.kind == url
      normalizedURL = canonicalizeURL(request.url)
      content = createOrResolveCustomWebContent(
        normalizedURL,
        userConfirmedPreview = request.localPreview
      )

    ELSE
      content = createManualContent(
        stableID = UUID(),
        category = request.category,
        title = request.title,
        typedFields = request.fields,
        artwork = artworkStore.claimStagedAsset(stagedArtwork)
      )

    existing = libraryStore.findByContentAndInstanceKey(
      content.id,
      request.editionOrPlatformKey
    )

    effectiveKeepSeparate =
      request.keepSeparate OR identityPlan is keepSeparate(reason)
    effectiveKeepSeparateReason =
      request.keepSeparateReason OR identityPlan?.reason

    IF existing exists AND effectiveKeepSeparate is not explicit
      RETURN Failure(Duplicate(existing.id, [existing]))
    IF existing exists AND effectiveKeepSeparate is explicit
      REQUIRE effectiveKeepSeparateReason is nonempty

    item =
      IF existing exists AND effectiveKeepSeparate is explicit
      THEN create LibraryItem(
        UUID(),
        content.id,
        separateInstanceReason = effectiveKeepSeparateReason
      )
      ELSE existing OR create LibraryItem(UUID(), content.id)
    placement =
      IF request.placement == none THEN none
      ELSE place(item, request.placement)

    captureEvent = ItemCaptured(item.id, content.id, placement, request.sourceNote)
    events = [captureEvent]
    localJobs = enrichmentJobs(content)

    MATCH request.postCaptureAction
      none:
        no additional event
      startTracking(config):
        session, sessionEvents = startTrackingInternal(
          item.id,
          config,
          expectedItemSessionRevision = request.expectedItemSessionRevision,
          envelope,
          semanticChildKey = "capture-session"
        )
        events += sessionEvents
      quickLog(input):
        quickLogEvents = planQuickLogEvents(
          item.id,
          input,
          stagedQuickLogAssets,
          envelope,
          childKeyPrefix = "capture-quick-log"
        )
        logEvent = quickLogEvents.first(LogEvent)
        events += quickLogEvents

    RETURN CaptureResult(item.id, placement, session?, logEvent?),
      events,
      cloudAndAdapterOutbox(events) + localJobs
  }
  artworkService.deleteIfUnclaimed(stagedArtwork)
  attachmentService.deleteIfUnclaimed(stagedQuickLogAssets)
  RETURN result
END
```

If capture begins from a Smart List, the storage destination defaults to Pile
or an explicitly selected regular list. A Smart List never owns membership.
Starting tracking or Quick Log is a post-capture action, not a list placement.
The RSS branch is routed before the transaction so `executeCommand` is never
nested inside another `executeCommand`.
URL network metadata is fetched by the durable enrichment job after local
capture; the local transaction never waits on an arbitrary webpage.

### `PS-PILE-001` — Triage Pile entries

```text
FUNCTION triagePile(entryIDs, action, envelope)
  RETURN executeCommand(envelope) {
    entries = pileStore.fetch(entryIDs)
    REQUIRE entries.count == entryIDs.count

    PREVIEW affected item count and invalid actions

    FOR entry IN entries
      MATCH action
        addToList(listID):
          ensureListEntry(listID, entry.itemID)
          keepPilePlacement(entry.id)
        moveToList(listID):
          ensureListEntry(listID, entry.itemID)
          removePilePlacement(entry.id, preserveForUndo = true)
        clearFromPile:
          removePilePlacement(entry.id, preserveForUndo = true)

    event = PileBatchTriaged(entryIDs, action)
    RETURN batchResult(entries), [event], cloudOutbox(event)
  }
END
```

Pile triage changes placement only. “Start tracking” routes to
`PS-TRACK-001`; archive/trash routes to `PS-DELETE-001`. Those commands are not
smuggled into a `PileBatchTriaged` event and never lose their child events.

### `PS-LIST-001` — Manage list/group lifecycle and entry completion

```text
FUNCTION previewListStructureChange(action, accountNamespace) -> ListStructurePreview
  binding = storeCoordinator.activeBinding()
  REQUIRE binding.accountNamespace == accountNamespace
  REQUIRE action is one of:
    createGroup(input, neighbors)
    createList(kind, input, groupID?, neighbors)
    rename(ownerID, title, baseRevision)
    move(ownerID, destinationGroupID?, neighbors, baseRevision)
    duplicateList(listID, membershipChoice, destination, baseRevision)
    duplicateGroup(groupID, descendantChoice, destination, baseRevision)
    archive(ownerID, childListChoice?, baseRevision)
    trash(ownerID, childListChoice?, baseRevision)
    restore(ownerID, destination?, baseRevision)

  IF action is createList
    REQUIRE kind in [todo, collection, smart]; Pile is the fixed system
      presentation over PileEntry and is never created as a DowntimeList

  REQUIRE no list/group action can resolve the system Pile presentation for rename,
    duplicate, archive, trash, or move
  snapshot = listStructureStore.readDependencySnapshot(
    action,
    accountNamespace
  )
  REQUIRE every referenced group/list/neighbor belongs to accountNamespace
  REQUIRE supplied neighbors are adjacent after excluding the moving owner
  REQUIRE childListChoice is explicit when a group has child lists
  REQUIRE membershipChoice in [structureOnly, copyActivePlacements]
    when duplicating a regular list
  REQUIRE membershipChoice == structureOnly when duplicating a Smart List
  REQUIRE descendantChoice in [
    groupOnly,
    copyListsWithoutPlacements,
    copyListsAndActivePlacements
  ] when duplicating a group

  preview = ListStructurePreview(
    previewID = UUID(),
    accountNamespace,
    storeBindingID = binding.id,
    storeGeneration = binding.generation,
    action,
    baseRevisionVector = snapshot.revisionVector,
    dependencyDigest = digest(snapshot.ownerIDsAndRevisions),
    affectedGroups = snapshot.groupCount,
    affectedLists = snapshot.listCount,
    affectedPlacements = snapshot.entryCount,
    resultingHierarchy = listStructurePlanner.simulate(action, snapshot),
    issuedAt = clock.now,
    expiresAt = issuedAt + previewTTL
  )
  preview = signOperationalPreview(preview)
  previewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION commitListStructureChange(previewID, envelope)
  RETURN executeCommand(envelope) {
    preview = previewStore.requireFresh(previewID)
    verifyOperationalPreview(preview, envelope)
    REQUIRE listStructureStore.revisionVector(preview.action)
      == preview.baseRevisionVector
    REQUIRE listStructureStore.dependencyDigest(preview.action)
      == preview.dependencyDigest

    events = listStructurePlanner.planEvents(
      preview.action,
      entityIDFactory = deterministicChildEntityID(envelope.operationID),
      eventChildKeyPrefix = "list-structure"
    )
    REQUIRE events preserve these invariants:
      fixed system Pile presentation and its PileEntry ledger remain unaffected and
        undeletable by list/group structure commands
      a group is optional for every list
      duplicate list placements reference existing LibraryItems rather than
        copying LibraryItem, session, rating, note, or LogEvent owners
      duplicated groups create new group/list identities under the explicit
        descendant choice and never copy canonical LibraryItems
      every duplicate Smart List copies its versioned rule and creates no ListEntry
      archive and trash are distinct recoverable lifecycle states
      restoring an owner resolves title/rank conflicts explicitly

    RETURN listStructureProjection.applying(events),
      events,
      cloudOutbox(events)
  }
END

FUNCTION mutateListPlacements(itemIDs, action, envelope)
  RETURN executeCommand(envelope) {
    REQUIRE itemIDs is nonempty and unique
    items = libraryStore.requireAllActive(itemIDs)
    REQUIRE every item.accountNamespace == envelope.accountNamespace
    REQUIRE action is one of:
      addToList(listID, baseRevision)
      removeFromList(listID, baseRevision)
      moveBetweenLists(fromListID, toListID, baseRevisionVector)
      copyBetweenLists(fromListID, toListID, baseRevisionVector)
    REQUIRE every referenced list is active, regular, and account-scoped
    REQUIRE every referenced list revision matches the supplied base
    REQUIRE Smart Lists are never placement destinations

    events = []
    FOR item IN items stable itemID order
      MATCH action
        addToList(listID):
          IF active placement already exists CONTINUE
          events += ListEntryAdded(
            listID,
            item.id,
            entryID = deterministicChildEntityID(
              envelope.operationID,
              "add:" + listID + ":" + item.id
            )
          )
        removeFromList(listID):
          entry = listEntryStore.requireActive(listID, item.id)
          events += ListEntryRemoved(entry.id, preserveForUndo = true)
        moveBetweenLists(fromListID, toListID):
          source = listEntryStore.requireActive(fromListID, item.id)
          IF no active destination placement exists
            events += ListEntryAdded(
              toListID,
              item.id,
              deterministicChildEntityID(
                envelope.operationID,
                "move-add:" + toListID + ":" + item.id
              )
            )
          events += ListEntryRemoved(source.id, preserveForUndo = true)
        copyBetweenLists(fromListID, toListID):
          listEntryStore.requireActive(fromListID, item.id)
          IF no active destination placement exists
            events += ListEntryAdded(
              toListID,
              item.id,
              deterministicChildEntityID(
                envelope.operationID,
                "copy:" + toListID + ":" + item.id
              )
            )

    RETURN placementMutationSummary(items, events),
      events,
      cloudOutbox(events)
  }
END

FUNCTION changeListPresentation(listID, patch, baseRevision, envelope)
  stagedCover = artworkService.stageAndValidate(
    patch.coverArtwork,
    protection = protectedTemporary,
    stripUnneededMetadata = true
  )
  result = executeCommand(envelope) {
    list = listStore.requireActive(listID)
    REQUIRE list.accountNamespace == envelope.accountNamespace
    REQUIRE list.revision == baseRevision
    REQUIRE patch contains only:
      titlePresentation, layout, artworkShape, grouping, sorting,
      manualOrderEnabled, completedVisibility, pinned, itemPinChanges,
      markdownDescription, coverArtwork, titleVisibility, persistentFilter
    VALIDATE grouping/sorting fields exist and are compatible with the list
    REQUIRE manual ranks are preserved when switching away from manual display
    REQUIRE every pinned item has an active placement in listID
    description = sanitizeLocalMarkdownDocument(patch.markdownDescription)
    filter =
      IF patch.persistentFilter exists
      THEN regularListFilterValidator.validateVersioned(
        patch.persistentFilter,
        currentFieldSchema
      )
      ELSE unchanged
    coverAsset = artworkStore.claimStagedAsset(stagedCover)
    event = ListPresentationChanged(
      listID,
      validatedPatch = listPresentationValidator.validate(patch).including(
        description,
        filter,
        coverAsset
      ),
      previousRevision = baseRevision
    )
    REQUIRE filter is only a derived view over existing ListEntries and creates
      no membership, LibraryItem, or duplicate placement
    RETURN listPresentationProjection.applying(event),
      [event],
      cloudOutbox(event)
  }
  artworkService.deleteIfUnclaimed(stagedCover)
  RETURN result
END

FUNCTION changeListGroupPresentation(groupID, patch, baseRevision, envelope)
  RETURN executeCommand(envelope) {
    group = listGroupStore.requireActive(groupID)
    REQUIRE group.accountNamespace == envelope.accountNamespace
    REQUIRE group.revision == baseRevision
    REQUIRE patch contains only title, sanitizedMarkdownNote,
      accessibleSystemImage, titleVisibility, pinnedWithinGroups, or collapsed
    event = ListGroupPresentationChanged(
      groupID,
      listGroupPresentationValidator.validate(patch),
      previousRevision = baseRevision
    )
    RETURN listGroupProjection.applying(event), [event], cloudOutbox(event)
  }
END

ON custom-field/category schema change
  revalidate versioned persistent regular-list filters;
  record invalid filters as disabled-and-repairable with missing field paths,
  never delete the filter or materialize membership

FUNCTION completeListEntry(listEntryID, occurredAt, baseRevision, envelope)
  RETURN executeCommand(envelope) {
    entry = listEntryStore.requireActive(listEntryID)
    list = listStore.requireActive(entry.listID)
    REQUIRE list.kind in [todo, collection] and entry is a materialized manual
      ListEntry; Smart results and PileEntry are not completion owners
    REQUIRE entry.accountNamespace == envelope.accountNamespace
    REQUIRE entry.revision == baseRevision OR return fieldConflict

    IF entry.completion is already active
      RETURN current result, [], []

    mark entry completion active at occurredAt
    logEvent =
      IF list.completionLogPolicy == addToLogbook
      THEN ensureCompletionLog(
        libraryItemID = entry.itemID,
        occurrenceKey = envelope.operationID,
        occurredAt = occurredAt,
        source = listEntry(listEntryID)
      )
      ELSE none

    visibility =
      IF list.type == todo THEN completedSection
      ELSE remainInPlace

    event = ListEntryCompleted(entry.id, list.id, visibility, logEvent?.id)
    events = compact([event, logEvent])
    RETURN visibility, events, cloudAndAdapterOutbox(events)
  }
END

FUNCTION reopenListEntry(listEntryID, reason, baseRevision, envelope)
  RETURN executeCommand(envelope) {
    entry = listEntryStore.requireCompleted(listEntryID)
    list = listStore.requireActive(entry.listID)
    REQUIRE list.kind in [todo, collection] and entry is a materialized manual
      ListEntry; Smart results and PileEntry cannot be reopened as entry completion
    REQUIRE entry.accountNamespace == envelope.accountNamespace
    REQUIRE entry.revision == baseRevision OR return fieldConflict
    REQUIRE reason is nonempty
    completion = listEntryCompletionStore.requireActive(entry.id)
    event = ListEntryCompletionReversed(
      entry.id,
      reversesEventID = completion.eventID,
      reason,
      occurredAt = envelope.occurredAt
    )
    RETURN activeListEntryProjection,
      [event],
      cloudOutbox(event)
  }
END

FUNCTION setListEntryHidden(listEntryID, hidden, baseRevision, envelope)
  RETURN executeCommand(envelope) {
    entry = listEntryStore.requireActive(listEntryID)
    list = listStore.requireActive(entry.listID)
    REQUIRE list.kind in [todo, collection] and entry is a materialized manual
      ListEntry; hiding a derived Smart result must target an explicit canonical
      owner instead
    REQUIRE entry.accountNamespace == envelope.accountNamespace
    REQUIRE entry.revision == baseRevision OR return fieldConflict
    IF entry.hidden == hidden RETURN current result, [], []
    event = ListEntryVisibilityChanged(
      entry.id,
      hidden,
      previousRevision = baseRevision,
      occurredAt = envelope.occurredAt
    )
    RETURN listEntryProjection.applying(event), [event], cloudOutbox(event)
  }
END
```

Completing one entry never changes another entry for the same item. Creating a
Logbook occurrence is an explicit list policy (or per-action override), not an
automatic consequence of changing presentation state. Reopening a list entry
reverses only that placement's completion. It does not remove a Logbook
occurrence already created by explicit policy; correcting that history uses
`PS-LOG-001` so the consequence is visible and auditable.

### `PS-RANK-001` — Reorder deterministically

```text
FUNCTION moveEntry(collectionID, entryID, afterID?, beforeID?, baseRevision, envelope)
  RETURN executeCommand(envelope) {
    collection = orderedStore.require(collectionID)
    REQUIRE collection.revision == baseRevision
    entry = collection.requireEntry(entryID)
    REQUIRE afterID != entryID AND beforeID != entryID
    REQUIRE afterID or beforeID is present, unless collection has one entry

    neighbors = collection.validateInsertionNeighbors(
      movingEntryID = entryID,
      afterID,
      beforeID
    )
    REQUIRE every supplied neighbor belongs to collectionID
    REQUIRE neighbors are adjacent after temporarily removing entryID
    REQUIRE neighbors.leftRank < neighbors.rightRank when both exist

    leftRank = neighbors.leftRank OR negativeInfinity
    rightRank = neighbors.rightRank OR positiveInfinity
    newRank = fractionalRank.between(leftRank, rightRank, envelope.deviceID)
    event = EntryReordered(
      collectionID,
      entryID,
      fromRank = entry.rank,
      toRank = newRank,
      baseRevision
    )
    RETURN newRank, [event], cloudOutbox(event)
  }
END

BACKGROUND rebalance ranks only when key length exceeds threshold
REBALANCE uses a collection revision and retries on concurrent edits
SORT ties by rank, then stableID
```

### `PS-SMART-001` — Evaluate a Smart List

```text
FUNCTION evaluateSmartList(smartListID, cursor, pageSize) -> Page<LibraryItem>
  rule = smartListStore.require(smartListID).versionedRule
  validation = smartRuleValidator.validate(rule, currentFieldSchema)

  IF validation.invalid
    RETURN Failure(Validation("smart_rule_invalid", recovery = editRule))

  predicate = smartRuleCompiler.compile(rule)
  RETURN queryLibrary(
    filter = predicate,
    sort = rule.sort,
    cursor,
    pageSize
  )
END

ON relevant item, field, tracking, or list event
  invalidate only Smart Lists whose dependency set intersects event.fields

ON clock boundary, timezone change, calendar change, or locale change
  invalidate Smart Lists declaring relative-date/time dependencies

FUNCTION recordSmartRuleInvalidation(smartListID, schemaRevision, reason, envelope)
  RETURN executeCommand(envelope) {
    event = SmartRuleInvalidated(smartListID, schemaRevision, reason)
    RETURN invalidRuleProjection, [event], cloudOutbox(event)
  }
END

FUNCTION saveSmartListRule(smartListID?, ruleInput, baseRevision?, envelope)
  validation = smartRuleValidator.validate(ruleInput, currentFieldSchema)
  IF validation.invalid
    RETURN Failure(Validation(
      "smart_rule_invalid",
      field = validation.path,
      recovery = editRule
    ))
  preview = evaluateRuleAgainstConsistentSnapshot(
    validation.versionedRule,
    sampleLimit,
    exactCount = true
  )

  RETURN executeCommand(envelope) {
    IF smartListID exists
      list = smartListStore.requireActive(smartListID)
      REQUIRE list.accountNamespace == envelope.accountNamespace
      REQUIRE list.revision == baseRevision
      event = SmartListRuleRevised(
        smartListID,
        validation.versionedRule,
        dependencySet = validation.dependencies,
        previewDigest = preview.digest
      )
    ELSE
      smartListID = deterministicEntityID(envelope.operationID)
      event = SmartListCreated(
        smartListID,
        validation.versionedRule,
        dependencySet = validation.dependencies,
        previewDigest = preview.digest
      )
    REQUIRE event creates no physical ListEntry
    RETURN smartListProjection.applying(event), [event], cloudOutbox(event)
  }
END

FUNCTION repairInvalidSmartListRule(
  smartListID,
  replacementRule,
  baseRevision,
  envelope
)
  invalid = smartListStore.requireInvalid(smartListID)
  REQUIRE invalid.accountNamespace == envelope.accountNamespace
  REQUIRE invalid.revision == baseRevision
  RETURN saveSmartListRule(
    smartListID,
    replacementRule,
    baseRevision,
    envelope.withCanonicalCommandType("repairSmartListRule")
  )
END
```

`evaluateSmartList` is a pure read. Schema migration or a dependency-change
job records invalid state through the command boundary; a query never performs
an incidental write.

### `PS-CUSTOMIZE-001` — Evolve categories and custom fields safely

```text
FUNCTION createCustomizationDefinition(kind, input, envelope)
  RETURN executeCommand(envelope) {
    REQUIRE kind in [tag, category, customField]
    IF kind == customField
      REQUIRE input.type in [
        text, number, date, link, checkbox, singleSelect, multiSelect
      ]
      REJECT formula and currency as deferred definition types
      IF input.type in [singleSelect, multiSelect]
        REQUIRE every option has a stable ID and nonempty display label
        REQUIRE option IDs are unique within the definition
    VALIDATE title, symbol/artwork shape, type, options, category assignments,
      tracking defaults, and allowed target kinds as applicable
    definitionID = deterministicEntityID(envelope.operationID)
    event = CustomizationDefinitionCreated(
      definitionID,
      kind,
      validatedInput = customizationValidator.validate(kind, input)
    )
    RETURN customizationProjection.applying(event),
      [event],
      cloudOutbox(event)
  }
END

FUNCTION reviseCustomizationDefinition(definitionID, patch, baseRevision, envelope)
  RETURN executeCommand(envelope) {
    definition = customizationStore.requireActive(definitionID)
    REQUIRE definition.accountNamespace == envelope.accountNamespace
    REQUIRE definition.revision == baseRevision
    REQUIRE patch changes only presentation, assignments, defaults, or other
      fields proven non-lossy by customizationValidator
    REQUIRE type/option removal/retirement/trash routes through the signed
      dependency preview below
    event = CustomizationDefinitionRevised(
      definitionID,
      customizationValidator.validateNonLossyPatch(definition, patch),
      previousRevision = baseRevision
    )
    RETURN customizationProjection.applying(event),
      [event],
      cloudOutbox(event)
  }
END

FUNCTION setTagAssignments(itemIDs, tagID, assigned, baseRevisionVector, envelope)
  RETURN executeCommand(envelope) {
    tag = tagStore.requireActive(tagID)
    REQUIRE tag.accountNamespace == envelope.accountNamespace
    items = libraryStore.requireAllActive(itemIDs)
    REQUIRE every item.accountNamespace == envelope.accountNamespace
    REQUIRE assignment revisions match baseRevisionVector
    events = items.stableOrder.map { item ->
      IF assigned
      THEN TagAssigned(item.id, tagID, semanticChildKey = item.id)
      ELSE TagUnassigned(item.id, tagID, semanticChildKey = item.id)
    }.filter(changesCurrentMembership)
    RETURN tagAssignmentProjection.applying(events),
      events,
      cloudOutbox(events)
  }
END

FUNCTION setCustomFieldValue(target, definitionID, action, baseRevision, envelope)
  RETURN executeCommand(envelope) {
    definition = fieldDefinitionStore.requireActive(definitionID)
    targetRecord = customFieldTargetStore.requireActive(target)
    REQUIRE definition.accountNamespace == envelope.accountNamespace
    REQUIRE targetRecord.accountNamespace == envelope.accountNamespace
    REQUIRE target.kind in definition.allowedTargetKinds
    REQUIRE fieldValueProjection.revision(target, definitionID) == baseRevision
    REQUIRE action is set(rawTypedValue) OR clear
    event =
      IF action is set(rawTypedValue)
      THEN CustomFieldValueSet(
        target,
        definitionID,
        definitionVersion = definition.version,
        typedValue = fieldValidator.validate(definition, rawTypedValue)
      )
      ELSE CustomFieldValueCleared(target, definitionID)
    RETURN fieldValueProjection.applying(event), [event], cloudOutbox(event)
  }
END

FUNCTION previewCustomizationChange(targetID, proposedChange, accountNamespace)
  binding = storeCoordinator.activeBinding()
  REQUIRE binding.accountNamespace == accountNamespace
  target = customizationStore.require(targetID)
  REQUIRE target.accountNamespace == accountNamespace
  dependencies = dependencyIndex.pageAllReferences(targetID)
  preview = CustomizationPreview(
    previewID = UUID(),
    accountNamespace,
    storeBindingID = binding.id,
    storeGeneration = binding.generation,
    targetID,
    baseRevision = target.revision,
    proposedChange,
    dependencyDigest = digest(dependencies.stableIDsAndRevisions),
    affectedItems = dependencies.itemCount,
    affectedSmartLists = dependencies.smartListCount,
    affectedImportsAndExports = dependencies.mappingCount,
    incompatibleValues = validateValuesAgainst(proposedChange),
    allowedChoices = [
      disableKeepData,
      migrateValues(explicitMapping),
      retireReadOnly,
      trashAfterVerifiedBackup
    ] filtered by proposedChange,
    issuedAt = clock.now,
    expiresAt = issuedAt + previewTTL
  )
  preview = signOperationalPreview(preview)
  previewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION commitCustomizationChange(previewID, choice, envelope)
  RETURN executeCommand(envelope) {
    preview = previewStore.requireFresh(previewID)
    verifyOperationalPreview(preview, envelope)
    REQUIRE preview.baseRevision == customizationStore.revision(preview.targetID)
    REQUIRE preview.dependencyDigest == dependencyIndex.digest(preview.targetID)
    REQUIRE choice in preview.allowedChoices
    childEvents = []

    MATCH choice
      disableKeepData:
        event = CustomizationDisabled(preview.targetID)
      migrateValues(mapping):
        REQUIRE mapping handles every incompatible active value
        event, childEvents = planVersionedValueMigration(preview, mapping)
      retireReadOnly:
        event = CustomizationRetired(preview.targetID)
      trashAfterVerifiedBackup:
        REQUIRE recentVerifiedBackupReceipt
        event, childEvents = planDependencyAwareTrash(preview)

    events = [event] + childEvents
    RETURN changeSummary, events, cloudOutbox(events)
  }
END
```

Renaming or restyling creates an ordinary revision. Type changes, option
removal, category deletion, and field retirement never coerce or cascade values
without the dependency preview and an explicit choice.

## Tracking and history

### `PS-TRACK-001` — Start a tracking session

```text
FUNCTION startTracking(
  itemID,
  requestedConfig,
  expectedItemSessionRevision,
  envelope
)
  RETURN executeCommand(envelope) {
    session, events = startTrackingInternal(
      itemID,
      requestedConfig,
      expectedItemSessionRevision,
      envelope,
      semanticChildKey = "tracking-session"
    )
    RETURN session, events, cloudAndAdapterOutbox(events)
  }
END

FUNCTION startTrackingInternal(
  itemID,
  requestedConfig,
  expectedItemSessionRevision,
  envelope,
  semanticChildKey
)
  item = libraryStore.requireActive(itemID)
  REQUIRE sessionStore.lifecycleRevisionForItem(itemID)
    == expectedItemSessionRevision OR return staleSessionLifecycle
  currentSession = sessionStore.activeOrPausedForItem(itemID)

  IF currentSession exists
    RETURN Failure(Conflict(currentSession.id, "open or end current session"))
  IF requestedConfig.mode == quickLog
    RETURN Failure(Validation(
      "quick_log_has_no_active_session",
      recovery = recordQuickLog
    ))

  config = validateAndVersionConfiguration(item, requestedConfig)
  session = TrackingSession(
    id = deterministicChildEntityID(envelope.operationID, semanticChildKey),
    itemID,
    configVersionID = config.id,
    state = active,
    startedAt = envelope.occurredAt,
    startedFromItemSessionRevision = expectedItemSessionRevision
  )
  event = TrackingStarted(
    session.id,
    itemID,
    config.id,
    expectedItemSessionRevision,
    occurredAt = envelope.occurredAt,
    recordedAt = envelope.recordedAt,
    source = envelope.source
  )
  RETURN session, [event]
END

ON merge of TrackingStarted or terminal session events
  COMPARE their declared item/session lifecycle base revisions and causal graph
  IF concurrent starts share one item lifecycle base
    choose the lexicographically smallest stable event ID only as the
      deterministic projected active-session winner; never use device time
    mark an empty loser `supersededBeforeUse`
    IF a losing session already owns authored progress/journal/checkpoint data
      preserve it as a nonactive parallel-session conflict with explicit
        keep-separate, move, or discard-empty repair; never delete its facts
  IF concurrent terminal actions share one session revision
    project the session as ended-with-conflict, expose one repair record, and
      withhold competing terminal-derived Logbook/adapter projections until a
      chosen terminal event compensates the other; never show two active states
  A causally later valid event may supersede an earlier event normally
END
```

### `PS-QUICKLOG-001` — Record Quick Log without a persistent session

```text
FUNCTION makeLogNowInput(civilClock)
  // Capture the instant and timezone as one environment observation so a
  // timezone change cannot split "today" across two reads.
  civilNow = civilClock.captureNow()
  RETURN QuickLogInput(
    occurredOn = LocalDate.from(
      civilNow.instant,
      calendar = prolepticGregorian,
      timeZone = civilNow.timeZoneID
    ),
    selectedIn = civilNow.timeZoneID
  )
END

FUNCTION recordQuickLog(itemID, input, envelope)
  stagedNoteAssets = attachmentService.stageAndValidate(
    input.note?.attachments OR [],
    protection = protectedTemporary,
    stripUnneededMetadata = true
  )
  result = executeCommand(envelope) {
    // executeCommand reserves the command ID and payload digest before this
    // validation. A durable failure therefore replays even if the day changes.
    REQUIRE input.occurredOn is a valid proleptic-Gregorian LocalDate
    REQUIRE input.selectedIn is a valid TimeZoneID
    latestAllowed = LocalDate.from(
      envelope.recordedAt,
      calendar = prolepticGregorian,
      timeZone = input.selectedIn
    )
    IF input.occurredOn > latestAllowed
      RETURN DurableFailure(
        futureQuickLogDate(
          selected = input.occurredOn,
          latestAllowed = latestAllowed
        )
      )

    events = planQuickLogEvents(
      itemID,
      input,
      stagedNoteAssets,
      envelope,
      childKeyPrefix = "quick-log"
    )
    RETURN events.first(LogEvent), events, cloudAndAdapterOutbox(events)
  }
  attachmentService.deleteIfUnclaimed(stagedNoteAssets)
  RETURN result
END

FUNCTION planQuickLogEvents(
  itemID,
  input,
  stagedNoteAssets,
  envelope,
  childKeyPrefix
) -> [DomainEvent]
  item = libraryStore.requireActive(itemID)
  occurrence = LogOccurrence.localDate(
    input.occurredOn,
    selectedIn = input.selectedIn
  )
  logEvent = QuickLogEvent(
    eventID = deterministicChildEventID(envelope.operationID, childKeyPrefix),
    itemID = item.id,
    occurrence = occurrence,
    recordedAt = envelope.recordedAt,
    source = envelope.source
  )
  noteEvent =
    IF input.note has text or stagedNoteAssets is not empty
    THEN PrivateNoteCreated(
      noteID = deterministicChildEntityID(
        envelope.operationID,
        childKeyPrefix + "-note"
      ),
      target = LogEvent(logEvent.eventID),
      safeDocument = sanitizeLocalDocument(input.note.text),
      assets = attachmentStore.claimStagedAssets(stagedNoteAssets),
      occurrence = occurrence
    )
    ELSE none
  RETURN compact([logEvent, noteEvent])
END
```

Quick Log is one of the five user-facing tracking modes, but its operation is
an occurrence command rather than a durable active `TrackingSession`. Optional
authored text and assets become a `PrivateNote` targeting that occurrence; a
LogEvent never embeds a second note field, and adapter filtering never publishes
the private note. The interactive app exposes `Log Now` and `Choose Date…`;
both submit date-only occurrences. Existing V2 history and explicit legacy
replay retain `instant` occurrences. No path converts a selected day to fake
midnight or noon. Logbook grouping uses the stored year/month/day for a
date-only occurrence and the query timezone only for a true instant.

### `PS-PROGRESS-001` — Record session-based progress

```text
FUNCTION recordProgress(sessionID, input, envelope)
  stagedPhotos = attachmentService.stageAndValidate(
    input.photos,
    protection = protectedTemporary,
    stripUnneededMetadata = true
  )
  result = executeCommand(envelope) {
    session = sessionStore.requireActiveOrPaused(sessionID)
    REQUIRE session.revision == input.expectedSessionRevision
      OR return staleSessionLifecycle
    config = trackingConfigStore.require(session.configVersionID)

    MATCH config.mode
      justEnjoying:
        RETURN Failure(Validation("no_measured_progress", recovery = changeMode))

      quickLog:
        RETURN Failure(Validation(
          "quick_log_has_no_active_session",
          recovery = recordQuickLog
        ))

      simpleCounter:
        REQUIRE input.kind in [absolute, delta, correction]
        prior = progressProjection.currentMeasurement(sessionID)
        REQUIRE input.occurredAt is valid for input.dateSemantics
        REQUIRE input.unit == config.unit
        IF input.kind == delta
          REQUIRE input.delta is finite and nonzero
          // Additive deltas are merged as a set of stable event IDs. A stale
          // observed revision is retained as provenance, not used to drop +1.
          next = prior.applyingDelta(input.delta)
        ELSE
          REQUIRE input.assertedValue is finite
          REQUIRE progressProjection.revision(sessionID)
            == input.expectedProgressRevision
          REQUIRE progressProjection.digest(sessionID)
            == input.expectedProgressDigest
            OR return inlineProgressConflict(prior, input)
          next = prior.asserting(input.assertedValue, semantics = input.kind)
        REQUIRE next.value >= 0
        IF next.total exists AND next.value > next.total
          REQUIRE input.explicitOverflowConfirmation
        event =
          IF input.kind == delta
          THEN CounterDeltaApplied(
            eventID = deterministicEventID(envelope.operationID),
            sessionID,
            delta = input.delta,
            unit = config.unit,
            observedProgressRevision = input.expectedProgressRevision,
            totalSnapshot = next.total,
            occurredAt = input.occurredAt,
            recordedAt = envelope.recordedAt,
            source = envelope.source,
            idempotencyKey = envelope.idempotencyKey
          )
          ELSE CounterValueAsserted(
            eventID = deterministicEventID(envelope.operationID),
            sessionID,
            assertedValue = input.assertedValue,
            unit = config.unit,
            semantics = input.kind,
            baseProgressRevision = input.expectedProgressRevision,
            baseProgressDigest = input.expectedProgressDigest,
            totalSnapshot = next.total,
            occurredAt = input.occurredAt,
            recordedAt = envelope.recordedAt,
            source = envelope.source,
            idempotencyKey = envelope.idempotencyKey
          )

      keepJournal:
        REQUIRE input.body or input.title or input.photos not empty
        assets = attachmentStore.claimStagedAssets(stagedPhotos)
        event = JournalEntryAdded(
          eventID = deterministicEventID(envelope.operationID),
          sessionID,
          title = input.title,
          body = input.body,
          assets,
          occurredAt = input.occurredAt,
          recordedAt = envelope.recordedAt,
          source = envelope.source
        )

      checkThingsOff:
        checkpoint = checkpointStore.requireVersioned(
          input.checkpointID,
          config.checkpointSetVersionID
        )
        IF input.completed == false
          REQUIRE input.correctionReason is nonempty
        event =
          IF input.completed
          THEN CheckpointCompleted(
            eventID = deterministicEventID(envelope.operationID),
            sessionID,
            checkpoint.id,
            input.occurredAt
          )
          ELSE CheckpointCompletionReversed(
            eventID = deterministicEventID(envelope.operationID),
            sessionID,
            checkpoint.id,
            reason = input.correctionReason
          )

    RETURN updatedProgressProjection, [event], cloudAndAdapterOutbox(event)
  }
  attachmentService.deleteIfUnclaimed(stagedPhotos)
  RETURN result
END

FUNCTION mutateCheckpointSet(itemID, action, baseRevision, envelope)
  RETURN executeCommand(envelope) {
    item = libraryStore.requireActive(itemID)
    REQUIRE item.accountNamespace == envelope.accountNamespace
    set = checkpointStore.requireOrCreateDefinitionSet(itemID)
    REQUIRE set.revision == baseRevision
    REQUIRE action is one of:
      add(title, afterID?, beforeID?)
      revise(checkpointID, titleOrMetadataPatch)
      reorder(checkpointID, afterID?, beforeID?)
      retire(checkpointID, replacementID?)

    events = checkpointDefinitionPlanner.planVersionedEvents(
      set,
      action,
      deterministicID = deterministicEntityID(envelope.operationID)
    )
    REQUIRE events preserve stable logical checkpoint IDs or explicit aliases
    REQUIRE historical completions retain their original definition version
    REQUIRE retire never deletes completion/skip/history evidence
    RETURN checkpointSetProjection.applying(events),
      events,
      cloudOutbox(events)
  }
END

FUNCTION previewBulkNumberCheckpoints(
  itemID,
  rangeInput,
  formattingRule,
  accountNamespace
)
  binding = storeCoordinator.activeBinding()
  REQUIRE binding.accountNamespace == accountNamespace
  item = libraryStore.requireActive(itemID)
  REQUIRE item.accountNamespace == accountNamespace
  REQUIRE rangeInput is finite, ordered, bounded, and nonempty
  preview = CheckpointBulkNumberPreview(
    previewID = UUID(),
    accountNamespace,
    storeBindingID = binding.id,
    storeGeneration = binding.generation,
    itemID,
    baseRevision = checkpointStore.definitionSetRevision(itemID),
    rows = checkpointNumberingPlanner.exactRows(rangeInput, formattingRule),
    dependencyDigest = checkpointStore.definitionDigest(itemID),
    issuedAt = clock.now,
    expiresAt = issuedAt + previewTTL
  )
  preview = signOperationalPreview(preview)
  previewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION commitBulkNumberCheckpoints(previewID, envelope)
  RETURN executeCommand(envelope) {
    preview = previewStore.requireFresh(previewID)
    verifyOperationalPreview(preview, envelope)
    REQUIRE checkpointStore.definitionSetRevision(preview.itemID)
      == preview.baseRevision
    REQUIRE checkpointStore.definitionDigest(preview.itemID)
      == preview.dependencyDigest
    events = preview.rows.map { row ->
      CheckpointDefined(
        deterministicChildEntityID(
          envelope.operationID,
          "checkpoint:" + row.logicalKey
        ),
        preview.itemID,
        row.title,
        row.rank,
        semanticChildKey = row.logicalKey
      )
    }
    RETURN checkpointSetProjection.applying(events),
      events,
      cloudOutbox(events)
  }
END

FUNCTION changeCheckpointDisposition(
  sessionID,
  checkpointIDs,
  action,
  baseRevision,
  envelope
)
  RETURN executeCommand(envelope) {
    session = sessionStore.requireActiveOrPaused(sessionID)
    REQUIRE session.accountNamespace == envelope.accountNamespace
    REQUIRE progressProjection.revision(sessionID) == baseRevision
    REQUIRE action in [skip, unskip]
    checkpoints = checkpointStore.requireAllInConfiguredVersion(
      checkpointIDs,
      session.configVersionID
    )
    events = checkpoints.stableOrder.map { checkpoint ->
      IF action == skip
      THEN CheckpointSkipped(sessionID, checkpoint.id)
      ELSE CheckpointUnskipped(sessionID, checkpoint.id)
    }.filter(changesCurrentDisposition)
    RETURN checkpointProgressProjection.applying(events),
      events,
      cloudAndAdapterOutbox(events)
  }
END

FUNCTION deriveChecklistProgress(sessionID) -> ChecklistProgress
  configured = checkpointStore.forSessionConfiguration(sessionID)
  skipped = checkpointProgress.activeSkipped(sessionID)
  eligible = configured excluding skipped
  completed = eligible.filter(checkpointProgress.isCompletedIn(sessionID))
  RETURN {
    completedCount: completed.count,
    eligibleCount: eligible.count,
    skippedCount: skipped.count,
    percent:
      IF eligible.isEmpty THEN unknownNoEligibleCheckpoints
      ELSE completed.count / eligible.count
  }
END
```

Progress may decrease through an explicit correction or intentional rewind.
Current progress is a projection, never the only stored fact.
Staged assets are protected and content-addressed before the database command;
the transaction only claims their metadata. Unclaimed staging is deleted on
failure and by a crash-recovery sweeper.

On sync, distinct `CounterDeltaApplied` event IDs commute and are each applied
once, so two offline `+1` operations become `+2`. Two asserted/correction values
from the same base, or an assertion concurrent with a delta whose intended
ordering cannot be proven, preserve every raw event and create a progress
conflict; DownTimed does not silently choose a device clock or discard intent.
A conflict resolution is a new asserted event referencing all competing event
IDs and their common base.

### `PS-TRACK-002` — Pause, resume, abandon, or cancel

Pause, Resume, and Cancel Empty are separate command types. The current app UI
creates each with source `.app` and injected current time; none accepts a
backdating field. Cancel Empty additionally requires explicit destructive
confirmation before its command exists.

```text
EMPTY_PROGRESS_V1_BYTES = UTF8(
  "com.downtimed.progress-projection/v1\n{\"events\":[]}"
)
EMPTY_PROGRESS_V1_SHA256_HEX =
  "b507ed3e2ff8baf0142fb25591bbfbefb92e0215b8d7904d31aa85862dc68ea9"

REQUIRE hex(SHA256(EMPTY_PROGRESS_V1_BYTES)) == EMPTY_PROGRESS_V1_SHA256_HEX

FUNCTION makePauseTrackingCommandFromSessionDetail(session, clock, ids)
  RETURN PauseTrackingCommand(
    id = ids.nextCommandID(),
    sessionID = session.id,
    sessionLifecycleBaseRevision = session.lifecycleRevision,
    progressBasis = session.progressBasis,
    occurredAt = clock.now,
    source = .app
  )
END

FUNCTION makeResumeTrackingCommandFromSessionDetail(session, clock, ids)
  RETURN ResumeTrackingCommand(
    id = ids.nextCommandID(),
    sessionID = session.id,
    sessionLifecycleBaseRevision = session.lifecycleRevision,
    progressBasis = session.progressBasis,
    occurredAt = clock.now,
    source = .app
  )
END

FUNCTION bindTrackerLifecycleCommandEnvelope(command, envelope)
  // The application gateway supplies the same complete envelope used by every
  // other command. Account namespace, store binding, store generation,
  // reservation, and retry context are never reconstructed from the command ID.
  REQUIRE envelope.idempotencyKey == command.id
  REQUIRE envelope.commandDigest == exactCommandDigest(command)
  REQUIRE envelope.occurredAt == command.occurredAt
  REQUIRE envelope.source == command.source
  RETURN envelope
END

FUNCTION pauseTracking(command: PauseTrackingCommand, envelope)
  REQUIRE command.source == .app
  envelope = bindTrackerLifecycleCommandEnvelope(command, envelope)
  RETURN executeCommand(envelope) {
    // executeCommand replays an immutable matching receipt or rejects command-ID
    // reuse before evaluating mutable aggregate state.
    session = sessionStore.require(command.sessionID)
    REQUIRE session.lifecycleRevision == command.sessionLifecycleBaseRevision
      OR return staleSessionLifecycle

    progress = progressProjection.snapshotForSession(command.sessionID)
    REQUIRE progress.revision == command.progressBasis.revision
      OR return staleProgressProjection
    REQUIRE progress.digest == command.progressBasis.digest
      OR return inlineProgressConflict(progress, command)
    REQUIRE session.state == active OR return invalidSessionState

    commitTime = clock.now
    lifecycleEventID = SessionLifecycleEventID(rawValue: command.id.rawValue)
    event = TrackingPaused(
      eventID = lifecycleEventID,
      sessionID = session.id,
      from = active,
      to = paused,
      baseSessionRevision = command.sessionLifecycleBaseRevision,
      resultingSessionRevision = command.sessionLifecycleBaseRevision + 1,
      baseProgressRevision = command.progressBasis.revision,
      baseProgressDigest = command.progressBasis.digest,
      occurredAt = command.occurredAt,
      recordedAt = commitTime,
      source = .app
    )
    // Preserve occurredAt exactly. Do not compare it with start/prior-event
    // timestamps or introduce a wall-clock ordering rule.
    projectedSession = session.applying(event)
    REQUIRE projectedSession.state == paused
    REQUIRE projectedSession remains the item's exclusive current session
    REQUIRE LibraryItem tracking lifecycle revision is unchanged

    outbox = deliveryPlanner.entriesForEligibleAdapters(event)
    // The current slice has no eligible adapter, so this is exactly empty and
    // no placeholder OutboxEntry is persisted.
    REQUIRE outbox.isEmpty IF deliveryPlanner.hasEligibleAdapter(event) == false
    RETURN PauseTrackingReceipt(
      command = command,
      session = projectedSession,
      committedAt = commitTime
    ), [event], outbox
  }
END

FUNCTION resumeTracking(command: ResumeTrackingCommand, envelope)
  REQUIRE command.source == .app
  envelope = bindTrackerLifecycleCommandEnvelope(command, envelope)
  RETURN executeCommand(envelope) {
    session = sessionStore.require(command.sessionID)
    REQUIRE session.lifecycleRevision == command.sessionLifecycleBaseRevision
      OR return staleSessionLifecycle

    progress = progressProjection.snapshotForSession(command.sessionID)
    REQUIRE progress.revision == command.progressBasis.revision
      OR return staleProgressProjection
    REQUIRE progress.digest == command.progressBasis.digest
      OR return inlineProgressConflict(progress, command)
    REQUIRE session.state == paused OR return invalidSessionState

    commitTime = clock.now
    lifecycleEventID = SessionLifecycleEventID(rawValue: command.id.rawValue)
    event = TrackingResumed(
      eventID = lifecycleEventID,
      sessionID = session.id,
      from = paused,
      to = active,
      baseSessionRevision = command.sessionLifecycleBaseRevision,
      resultingSessionRevision = command.sessionLifecycleBaseRevision + 1,
      baseProgressRevision = command.progressBasis.revision,
      baseProgressDigest = command.progressBasis.digest,
      occurredAt = command.occurredAt,
      recordedAt = commitTime,
      source = .app
    )
    // Preserve occurredAt exactly; it is provenance, not a new ordering key.
    projectedSession = session.applying(event)
    REQUIRE projectedSession.state == active
    REQUIRE projectedSession remains the item's exclusive current session
    REQUIRE LibraryItem tracking lifecycle revision is unchanged

    outbox = deliveryPlanner.entriesForEligibleAdapters(event)
    REQUIRE outbox.isEmpty IF deliveryPlanner.hasEligibleAdapter(event) == false
    RETURN ResumeTrackingReceipt(
      command = command,
      session = projectedSession,
      committedAt = commitTime
    ), [event], outbox
  }
END

FUNCTION abandonSession(sessionID, action, envelope)
  RETURN executeCommand(envelope) {
    session = sessionStore.requireActiveOrPaused(sessionID)
    REQUIRE session.revision == action.expectedSessionRevision
      OR return staleSessionLifecycle
    progressSnapshot = progressProjection.snapshotForSession(sessionID)
    REQUIRE progressSnapshot.revision == action.expectedProgressRevision
      OR return staleProgressProjection
    REQUIRE progressSnapshot.digest == action.expectedProgressDigest
      OR return inlineProgressConflict(progressSnapshot, action)

    event = TrackingAbandoned(
      sessionID,
      envelope.occurredAt,
      progressSnapshot,
      baseSessionRevision = action.expectedSessionRevision,
      baseProgressRevision = action.expectedProgressRevision,
      baseProgressDigest = action.expectedProgressDigest,
      recordedAt = envelope.recordedAt,
      source = envelope.source
    )

    events = [event]
    logDecision = resolveLogPolicy(
      itemID = session.itemID,
      outcome = abandoned,
      explicitChoice = action.logChoice
    )
    IF logDecision == addOccurrence
      events += TerminalLogRequested(
        sessionID,
        candidateTerminalEventRef = event,
        outcome = abandoned,
        progressSnapshot,
        envelope.occurredAt,
        baseSessionRevision = action.expectedSessionRevision,
        baseProgressRevision = action.expectedProgressRevision,
        baseProgressDigest = action.expectedProgressDigest
      )

    RETURN projectedSession.withTerminalStateProvisionalWhenApplicable,
      events,
      cloudAndDeferredTerminalAdapterOutbox(events)
  }
END

FUNCTION cancelEmptyTracking(command: CancelEmptyTrackingCommand, envelope)
  REQUIRE command.source == .app
  envelope = bindTrackerLifecycleCommandEnvelope(command, envelope)
  RETURN executeCommand(envelope) {
    session = sessionStore.require(command.sessionID)
    REQUIRE session.lifecycleRevision == command.sessionLifecycleBaseRevision
      OR return staleSessionLifecycle

    progress = progressProjection.snapshotForSession(command.sessionID)
    REQUIRE progress.revision == command.progressBasis.revision
      OR return staleProgressProjection
    REQUIRE progress.digest == command.progressBasis.digest
      OR return inlineProgressConflict(progress, command)
    REQUIRE session.state in [active, paused]
      OR return invalidSessionState(requested = cancelled)
    REQUIRE session.mode == justEnjoying
      OR return unsupportedTrackingMode(session.id, session.mode)
    REQUIRE progress == ProgressProjectionBasis.emptyV1
    REQUIRE session has no journal, checkpoint, rating, or LogEvent facts
      OR return sessionNotEmpty(session.id)

    commitTime = clock.now
    resultingRevision = checkedIncrement(command.sessionLifecycleBaseRevision)
      OR failClosed(corruptLifecycleRevision)
    event = TrackingSessionCancelled(
      eventID = SessionLifecycleEventID(rawValue: command.id.rawValue),
      sessionID = session.id,
      from = session.state,
      to = cancelled,
      baseSessionRevision = command.sessionLifecycleBaseRevision,
      resultingSessionRevision = resultingRevision,
      baseProgressRevision = command.progressBasis.revision,
      baseProgressDigest = command.progressBasis.digest,
      occurredAt = command.occurredAt,
      recordedAt = commitTime,
      source = .app
    )
    projectedSession = session.applying(event)
    REQUIRE projectedSession.state == cancelled
    REQUIRE projectedSession no longer owns the item's current-session claim
    REQUIRE LibraryItem tracking lifecycle revision is unchanged

    outbox = deliveryPlanner.entriesForEligibleAdapters(event)
    REQUIRE outbox.isEmpty IF deliveryPlanner.hasEligibleAdapter(event) == false
    RETURN CancelEmptyTrackingReceipt(
      command = command,
      session = projectedSession,
      committedAt = commitTime
    ), [event], outbox
  }
END
```

Pause/Resume and Cancel Empty each commit exactly one `SessionLifecycleEvent`
and zero `LogEvent` records. A paused session remains current and blocks Start;
an empty cancellation retains the immutable cancelled occurrence but releases
that current-session claim. The UI refreshes Enjoying after success and patches
direct detail only from the validated authoritative receipt; it does not reload
Logbook or infer success from a button's transient state. Dismissing the native
destructive Cancel Session confirmation creates no command and writes nothing.

### `PS-COMPLETE-001` — Complete without losing partial progress

```text
FUNCTION completeSession(
  sessionID,
  choice?,
  logChoice?,
  occurredAt,
  expectedSessionRevision,
  expectedProgressRevision,
  expectedProgressDigest,
  envelope
)
  RETURN executeCommand(envelope) {
    session = sessionStore.requireActiveOrPaused(sessionID)
    progress = progressProjection.forSession(sessionID)
    REQUIRE session.revision == expectedSessionRevision
      OR return staleSessionLifecycle
    REQUIRE progress.revision == expectedProgressRevision
      OR return staleProgressProjection
    REQUIRE progress.digest == expectedProgressDigest
      OR return inlineProgressConflict(progress, expectedProgressDigest)

    IF progress.isMeasurable AND progress.isBelowTotal
      REQUIRE choice in [finishAtCurrent, fillRemainingAndFinish]
    ELSE
      choice = finishAtCurrent

    IF choice == fillRemainingAndFinish
      syntheticProgressEvent = ProgressFilledByExplicitCompletion(
        from = progress.value,
        to = progress.total,
        occurredAt,
        baseSessionRevision = expectedSessionRevision,
        baseProgressRevision = expectedProgressRevision,
        baseProgressDigest = expectedProgressDigest,
        recordedAt = envelope.recordedAt,
        source = envelope.source
      )

    completedProgress =
      IF syntheticProgressEvent exists
      THEN progress.withValue(syntheticProgressEvent.to)
      ELSE progress

    completion = TrackingCompleted(
      sessionID,
      mode = choice,
      progressSnapshot = completedProgress,
      occurredAt,
      baseSessionRevision = expectedSessionRevision,
      baseProgressRevision = expectedProgressRevision,
      baseProgressDigest = expectedProgressDigest,
      recordedAt = envelope.recordedAt,
      source = envelope.source
    )

    logDecision = resolveLogPolicy(
      itemID = session.itemID,
      outcome = completed,
      explicitChoice = logChoice
    )
    logRequest =
      IF logDecision == addOccurrence
      THEN TerminalLogRequested(
        itemID = session.itemID,
        sessionID,
        candidateTerminalEventRef = completion,
        outcome = completed,
        progressSnapshot = completion.progressSnapshot,
        occurredAt,
        baseSessionRevision = expectedSessionRevision,
        baseProgressRevision = expectedProgressRevision,
        baseProgressDigest = expectedProgressDigest
      )
      ELSE none

    events = compact([syntheticProgressEvent, completion, logRequest])
    RETURN completionSummary.with(
        localState = completed,
        syncState = queued,
        logState = provisionalAwaitingTerminalResolution
      ),
      events,
      cloudAndDeferredTerminalAdapterOutbox(events)
  }
END
```

When category/list policy does not decide Logbook behavior, `logChoice` is
required and cancel writes nothing. Celebration UI starts only after the local
terminal command commits and obeys Reduce Motion; it does not imply network or
provider acceptance. A provisional LogEvent/provider intent is not published as
settled history until aggregate-epoch resolution, but normal completion UI never
waits for another device's ACK.

```text
JOB resolveSessionTerminalGeneration(
  sessionID,
  lifecycleBaseRevision,
  expectedAccountNamespace,
  expectedStoreBindingID,
  expectedStoreGeneration,
  expectedCloudWriteGeneration?
)
  ACQUIRE session resolver lease and exact store fence
  TRY
    REQUIRE active account/store/cloud generations match
    candidates = sessionEventStore.terminalCandidates(
      sessionID,
      lifecycleBaseRevision
    )
    IF expectedCloudWriteGeneration exists
      REQUIRE every candidate is durably uploaded
      expectedTerminalEpoch = controlEpochMirror.requireKnownExact(
        account = expectedAccountNamespace,
        aggregate = sessionID/lifecycleBaseRevision
      )
      terminalTransition = performControlEpochTransition(
        spec = (
          accountControlNamespace = stableAccountControlNamespace(
            expectedAccountNamespace
          ),
          controlZoneID = cloudBinding.controlZoneID,
          targetBindingScope = expected account/store/cloud generations,
          target = sessionID/lifecycleBaseRevision,
          expectedEpoch = expectedTerminalEpoch,
          nextEpoch = terminalBarrier(
            expectedTerminalEpoch + 1,
            candidateSetDigest = digest(candidates.immutableDigests)
          ),
          mutations = publish immutable terminal candidate-set barrier with
            registryPolicyVersion = resolved DEC-DEVICE-REGISTRY-001 version,
          REQUIRE an acknowledging device first uploaded every local candidate
            for this base; a newly observed candidate uses a higher epoch and a
            new complete set, superseding this barrier
        ),
        ownerOperationID = hash(
          "terminal-barrier",
          sessionID,
          lifecycleBaseRevision,
          digest(candidates.immutableDigests),
          expected account/store/cloud generations
        )
      )
      terminalBarrier = terminalTransition.requireExactPublishedBarrierRecord()
      REQUIRE terminalBarrier is still the current unsuperseded control epoch;
        a competing accepted CAS invalidates this attempt before finalization
      aggregateEpochReceipt = terminalTransition.requireAuthenticatedAcceptance(
        exact session/base/candidate-set digest, prior epoch, resulting epoch,
        account/store/cloud generation and publication server fence
      )
      REQUIRE no registered-device ACK snapshot was created or awaited for this
        ordinary completion. A later offline candidate carrying the retired base
        epoch is rejected/quarantined as a terminal conflict and cannot delay or
        supersede this accepted generation without an explicit higher-generation
        reopen/correction command
    ELSE
      REQUIRE local repository base-revision serialization proves no concurrent
        terminal candidate can still commit

    winner =
      IF one candidate causally dominates every other candidate
      THEN that candidate
      ELSE IF an explicit valid conflict resolution exists
      THEN its chosen candidate
      ELSE RETURN needsExplicitTerminalResolution(
        provisionalProjectionWinner = deterministic smallest stable candidate
          event ID,
        no LogEvent or adapter activation
      )
    resolutionEnvelope = stableChildOperationEnvelope(
      parentOperationID = winner.causalOperationID,
      childKey = hash("terminal-generation", sessionID, lifecycleBaseRevision),
      expected account/store fields,
      commandDigest = digest(candidates.immutableDigests, winner.eventID)
    )
    result = executeCommand(resolutionEnvelope) {
      REQUIRE candidate set and exact accepted aggregate-epoch transition still
        match; when candidates are incomparable, REQUIRE the explicit resolution
        also names and resolves that exact candidate set
      REQUIRE terminal control epoch still names the same unsuperseded barrier
      finalized = SessionTerminalGenerationFinalized(
        sessionID,
        lifecycleBaseRevision,
        winner.eventID,
        losingCandidateEventIDs = candidates.ids - winner.eventID
      )
      log =
        IF winner has an accepted TerminalLogRequested
        THEN LogEvent(
          eventID = deterministicChildEventID(
            resolutionEnvelope.operationID,
            "terminal-log"
          ),
          occurrenceKey = hash(
            sessionID,
            lifecycleBaseRevision,
            winner.eventID,
            "terminal-log"
          ),
          snapshot = winner.requestedLogSnapshot
        )
        ELSE none
      cancellations = adapterOutbox.cancelBlockedTerminalIntents(
        candidates.ids - winner.eventID
      )
      activation = adapterOutbox.activateWinnerIntentOnly(
        winner.eventID,
        dependsOn = finalized.eventID
      )
      RETURN FinalizedTerminalSummary(sessionID, winner.eventID, log?.eventID),
        compact([finalized, log]),
        cloudOutbox(compact([finalized, log])) +
          cancellations + activation
    }
    RETURN result
  FINALLY
    RELEASE store fence and resolver lease
END
```

Raw losing terminal candidates remain auditable but never become an active
LogEvent or adapter history occurrence. This deliberately trades delayed
external publication for not duplicating an irreversible history occurrence,
without making an offline registered device an acknowledgement dependency.

### `PS-REPEAT-001` — Rewatch, reread, replay, or relisten

```text
FUNCTION beginRepeat(
  itemID,
  previousEventID?,
  expectedItemSessionRevision,
  envelope
)
  RETURN executeCommand(envelope) {
    previous = logStore.find(previousEventID)
    IF previousEventID exists
      REQUIRE previous exists
      REQUIRE previous.libraryItemID == itemID
      IF previous.sessionID exists
        REQUIRE sessionStore.require(previous.sessionID).itemID == itemID
    config = chooseDefaultFromPreviousSession(previous?.sessionID)
    newSession, startEvents = startTrackingInternal(
      itemID,
      config,
      expectedItemSessionRevision,
      envelope,
      semanticChildKey = "repeat-session"
    )
    repeatEvent = RepeatSessionLinked(
      newSessionID = newSession.id,
      previousSessionID = previous?.sessionID,
      previousLogEventID = previous?.eventID
    )
    events = startEvents + [repeatEvent]
    RETURN newSession, events, cloudAndAdapterOutbox(events)
  }
END
```

The repeat command does not copy session-specific rating, journal, tag, note,
or custom-field values.

### `PS-REOPEN-001` — Correct an accidental session ending

```text
FUNCTION reopenEndedSession(
  sessionID,
  reason,
  expectedItemSessionRevision,
  envelope
)
  RETURN executeCommand(envelope) {
    endedSession = sessionStore.requireEnded(sessionID)
    REQUIRE sessionStore.activeOrPausedForItem(endedSession.itemID) is absent
    REQUIRE reason is nonempty

    correction = SessionEndMarkedAccidental(
      endedSessionID = sessionID,
      correctedEventID = endedSession.effectiveEndEventID,
      reason,
      occurredAt = envelope.occurredAt
    )
    successor, startEvents = startTrackingInternal(
      endedSession.itemID,
      trackingConfigStore.require(endedSession.configVersionID).asRequestedConfig(),
      expectedItemSessionRevision,
      envelope,
      semanticChildKey = "reopen-successor"
    )
    link = SuccessorSessionLinked(
      successorSessionID = successor.id,
      previousSessionID = endedSession.id,
      reason = reopenedAfterAccidentalEnd
    )
    events = [correction] + startEvents + [link]
    RETURN successor, events, cloudAndAdapterOutbox(events)
  }
END
```

Reopen preserves the ended session and mistaken ending event in the audit
ledger, marks that ending as accidental for Logbook projection, and creates a
linked successor session. A genuine new experience uses `PS-REPEAT-001` and
does not mark the prior ending accidental.

### `PS-MODE-001` — Change tracking mode safely

```text
FUNCTION previewTrackingModeChange(sessionID, newMode, accountNamespace)
  binding = storeCoordinator.activeBinding()
  REQUIRE binding.accountNamespace == accountNamespace
  oldSession = sessionStore.requireActiveOrPaused(sessionID)
  REQUIRE oldSession.accountNamespace == accountNamespace
  oldConfig = configStore.require(oldSession.configVersionID)
  REQUIRE newMode in supportedTrackingModes
  mapping = trackingModeMapper.preview(
    oldConfig,
    progressProjection.forSession(sessionID),
    newMode
  )
  preview = TrackingModeChangePreview(
    previewID = UUID(),
    accountNamespace,
    storeBindingID = binding.id,
    storeGeneration = binding.generation,
    sessionID,
    sessionRevision = oldSession.revision,
    newMode,
    sourceSnapshotDigest = digest(mapping.source),
    allowedChoices = mapping.allowedChoices,
    isLossy = mapping.isLossy,
    resultingSessionPolicy =
      newMode == quickLog ? noActiveSession : successorSession,
    issuedAt = clock.now,
    expiresAt = issuedAt + previewTTL
  )
  preview = signOperationalPreview(preview)
  previewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION changeTrackingMode(
  sessionID,
  previewID,
  mappingChoice,
  envelope
)
  RETURN executeCommand(envelope) {
    preview = previewStore.requireFresh(previewID)
    verifyOperationalPreview(preview, envelope)
    REQUIRE preview.sessionID == sessionID
    oldSession = sessionStore.requireActiveOrPaused(sessionID)
    REQUIRE oldSession.revision == preview.sessionRevision
    REQUIRE digest(progressProjection.forSession(sessionID))
      == preview.sourceSnapshotDigest
    REQUIRE mappingChoice in preview.allowedChoices

    newConfig = validateAndPlanConfigurationVersion(
      oldSession.itemID,
      preview.newMode,
      mappingChoice
    )
    endEvent = TrackingModeEnded(sessionID, reason = modeChanged)
    configEvent = TrackingConfigurationVersionCreated(
      newConfig.id,
      oldSession.itemID,
      preview.newMode
    )

    IF preview.newMode == quickLog
      quickLogDefault = ItemTrackingDefaultChanged(
        oldSession.itemID,
        newConfig.id,
        activeSessionID = none
      )
      history = PriorProgressRetainedWithoutActiveSession(
        oldSession.id,
        mappingChoice,
        sourceSnapshotDigest = preview.sourceSnapshotDigest
      )
      events = [endEvent, configEvent, quickLogDefault, history]
      RETURN ModeChangeResult(activeSession = none, newConfig.id),
        events,
        cloudOutbox(events)

    newSession = createSession(
      itemID = oldSession.itemID,
      startsAfter = oldSession.id,
      configVersionID = newConfig.id
    )
    startEvent = TrackingStarted(
      newSession.id,
      oldSession.itemID,
      newConfig.id,
      reason = modeChanged
    )
    carryEvent = ProgressMapped(
      fromSession = oldSession.id,
      toSession = newSession.id,
      mappingChoice,
      sourceSnapshotDigest = preview.sourceSnapshotDigest
    )

    events = [endEvent, configEvent, startEvent, carryEvent]
    RETURN ModeChangeResult(activeSession = newSession, newConfig.id),
      events,
      cloudOutbox(events)
  }
END
```

### `PS-RATING-001` — Set, correct, or clear a private rating

```text
FUNCTION changeRating(target, input, envelope)
  RETURN executeCommand(envelope) {
    REQUIRE target is LibraryItem | TrackingSession | LogEvent
    REJECT Checkpoint, Episode, and every other target kind
    REQUIRE input.action in [set, clear, correctPrior]
    targetRecord = ratingTargetStore.require(target)
    REQUIRE targetRecord.accountNamespace == envelope.accountNamespace
    REQUIRE ratingProjection.revision(target) == input.baseRevision

    IF input.action == set OR input.action == correctPrior
      REQUIRE input.rawScale has valid ordered bounds
      REQUIRE input.rawValue is within input.rawScale bounds
      IF input.action == correctPrior
        prior = ratingEventStore.require(input.priorEventID)
        REQUIRE prior.target == target
        REQUIRE prior is not already superseded by another correction,
          unless input explicitly resolves that correction conflict
      normalized = ratingNormalizer.lossAwareProjection(
        input.rawValue,
        input.rawScale
      )
      event = RatingSetOrCorrected(
        eventID = deterministicEventID(envelope.operationID),
        target,
        rawValue = input.rawValue,
        rawScale = input.rawScale,
        normalizedValue = normalized,
        correctsEventID = input.priorEventID,
        occurredAt = input.occurredAt,
        recordedAt = envelope.recordedAt,
        source = envelope.source
      )
    ELSE
      activeEventID = ratingProjection.activeEventID(target)
      REQUIRE activeEventID exists
      event = RatingCleared(
        eventID = deterministicEventID(envelope.operationID),
        target,
        clearsEventID = activeEventID,
        occurredAt = input.occurredAt
      )

    RETURN ratingProjection.applying(event),
      [event],
      cloudAndAdapterOutbox(event)
  }
END
```

`0` is a valid value on scales that include it and is never treated as
unrated. Display-scale changes reproject from the retained raw scale/value;
they do not rewrite rating history or cause adapter round-trip oscillation.

### `PS-NOTE-001` — Create, revise, or remove a private note

```text
FUNCTION mutatePrivateNote(target, action, content, envelope)
  stagedAttachments = attachmentService.stageAndValidate(
    content?.attachments OR [],
    protection = protectedTemporary,
    stripUnneededMetadata = true
  )
  result = executeCommand(envelope) {
    REQUIRE target is LibraryItem | TrackingSession | Checkpoint |
      PodcastEpisode | LogEvent
    REQUIRE action in [
      create,
      revise(noteID, baseRevision),
      remove(noteID, baseRevision)
    ]
    targetRecord = noteTargetStore.requireActive(target)
    REQUIRE targetRecord.accountNamespace == envelope.accountNamespace

    MATCH action
      create:
        REQUIRE content.text or content.attachments not empty
        assets = attachmentStore.claimStagedAssets(stagedAttachments)
        event = PrivateNoteCreated(
          noteID = deterministicEntityID(envelope.operationID),
          target,
          safeDocument = sanitizeLocalDocument(content.text),
          assets,
          occurredAt = envelope.occurredAt
        )
      revise(noteID, baseRevision):
        note = noteStore.requireActive(noteID)
        REQUIRE note.target == target
        REQUIRE note.accountNamespace == envelope.accountNamespace
        REQUIRE note.revision == baseRevision OR return fieldConflict
        safePatch = sanitizeLocalDocumentPatch(content.textPatch)
        addedAssets = attachmentStore.claimStagedAssets(stagedAttachments)
        removedAssetIDs = validateOwnedAssetRemovals(
          noteID,
          content.removeAttachmentIDs
        )
        REQUIRE noteProjection.previewApplying(
          safePatch,
          addedAssets,
          removedAssetIDs
        ) has text or attachment, otherwise use remove
        event = PrivateNoteRevised(
          noteID,
          safeDocumentPatch = safePatch,
          addedAssets,
          removedAssetIDs,
          previousRevision = baseRevision
        )
      remove(noteID, baseRevision):
        note = noteStore.requireActive(noteID)
        REQUIRE note.target == target
        REQUIRE note.accountNamespace == envelope.accountNamespace
        REQUIRE note.revision == baseRevision OR return fieldConflict
        event = PrivateNoteRemoved(noteID, previousRevision = note.revision)

    RETURN noteProjection.applying(event), [event], cloudOutbox(event)
  }
  attachmentService.deleteIfUnclaimed(stagedAttachments)
  RETURN result
END
```

The `PrivateNote` record and its attachment bytes are never published socially,
pushed to Trakt, or included in a V1 list package. Removal uses a
tombstone/compensating event, and attachment bytes follow backup, privacy, and
retention policy.

### `PS-PEOPLE-001` — Manage a private companion reference and context

```text
FUNCTION mutatePersonReference(action, input, envelope)
  RETURN executeCommand(envelope) {
    REQUIRE action in [create, revise(personID, baseRevision), archive(personID)]
    REQUIRE normalizedNonemptyName(input.name)
    REQUIRE input contains no DownTimed account, profile, follower, or sharing ID
    event = buildPersonReferenceEvent(action, input, envelope.operationID)
    RETURN personProjection.applying(event), [event], cloudOutbox(event)
  }
END

FUNCTION setPersonContext(target, personID, role, action, envelope)
  RETURN executeCommand(envelope) {
    person = personStore.require(personID)
    REQUIRE target is LibraryItem | TrackingSession | LogEvent
    REQUIRE role in [
      recommendedBy, watchedWith, playedWith, readWith,
      listenedWith, borrowedFrom, giftFrom
    ]
    REQUIRE action is attach OR remove(existingContextID, baseRevision)
    event = buildPersonContextEvent(target, person, role, action)
    RETURN personContextProjection.applying(event), [event], cloudOutbox(event)
  }
END

FUNCTION linkDeviceContact(personID, contactIdentifier, contactsPermission)
  REQUIRE contactsPermission == authorized
  REQUIRE personStore.exists(personID)
  STORE only in deviceLocalContactLinkStore
  NEVER enqueue, export, back up, or place in a list package
  RETURN device-local receipt
END
```

Provider-derived credits remain `ContentCredit` values and never automatically
match or merge with a `PersonReference`. Contacts denial or later removal leaves
the name-only PersonReference and every context intact.

## TV tracking

### `PS-TV-001` — Derive episode, season, and show progress

```text
TVAvailabilityCutoff =
    known(localDate, calendarID, releaseTimeZone, storefrontRegion?, policyVersion)
  | unknown(reason, storefrontRegion?, policyVersion)

FUNCTION makeTVAvailabilityCutoff(
  trustedInstant,
  calendarID,
  explicitReleaseTimeZone,
  storefrontRegion,
  policyVersion
) -> TVAvailabilityCutoff
  IF explicitReleaseTimeZone is absent
    RETURN unknown(
      reason = missingReleaseTimeZone,
      storefrontRegion,
      policyVersion
    )
  // Never silently use the recording device time zone.
  RETURN known(
    localDate = calendar.localDate(
      trustedInstant,
      explicitReleaseTimeZone,
      calendarID
    ),
    calendarID,
    releaseTimeZone = explicitReleaseTimeZone,
    storefrontRegion,
    policyVersion
  )
END

FUNCTION deriveTVProgress(
  showID,
  trackingPolicy,
  availabilityCutoff: TVAvailabilityCutoff,
  metadataAsOf: Instant
) -> TVProgress
  show = showStore.require(showID)
  showMetadata = show.metadataSnapshot(metadataAsOf)
  episodes = episodeStore.forShow(showID)
  metadataCoverage = episodeStore.coverageForShow(showID, metadataAsOf)
  durationSnapshot = episodeStore.durationSnapshotForShow(showID, metadataAsOf)

  policyEpisodes = episodes.filter {
    trackingPolicy.includeSpecials OR $0.seasonNumber != 0
  }
  released = policyEpisodes.filter {
    (
      $0.manuallyMadeAvailable
      OR releasePolicy.availabilityState($0, availabilityCutoff) == available
    )
  }
  availabilityUnknownCount = policyEpisodes.count {
    $0.manuallyMadeAvailable == false AND
    releasePolicy.availabilityState($0, availabilityCutoff) == unknown
  }

  eligible = released.filter(not completionStore.isSkipped($0.id))
  watched = eligible.filter(completionStore.isWatched)
  next = eligible
    .filter(not watched)
    .sort(by = trackingPolicy.episodeOrder)
    .first

  caughtUpState =
    IF metadataCoverage != completeForAsOf OR availabilityUnknownCount > 0
      THEN unknown
    ELSE IF released.isEmpty THEN noReleasedContent
    ELSE IF next is absent THEN caughtUp
    ELSE behind

  completeState =
    IF caughtUpState == unknown OR availabilityUnknownCount > 0 THEN unknown
    ELSE IF caughtUpState == caughtUp
      AND showMetadata.status == ended
      AND metadataCoverage == finalSeriesHierarchy
    THEN complete
    ELSE incomplete

  remainingEpisodes = eligible - watched
  knownDurationCount = remainingEpisodes
    .count(durationSnapshot.hasKnownDuration)
  knownRemainingSeconds = remainingEpisodes
    .filter(durationSnapshot.hasKnownDuration)
    .sum(durationSnapshot.seconds)
  unknownDurationCount = remainingEpisodes
    .count(not durationSnapshot.hasKnownDuration)
  remainingDuration = RemainingDuration(
    knownSeconds = knownRemainingSeconds,
    unknownDurationCount,
    state =
      IF unknownDurationCount == 0 THEN complete
      ELSE IF knownDurationCount > 0 THEN partial
      ELSE indeterminate
  )

  RETURN TVProgress(
    watched = watched.count,
    totalEligible = eligible.count,
    percent = safeDivide(watched.count, eligible.count),
    nextEpisodeID = next?.id,
    caughtUpState,
    availabilityUnknownCount,
    permanentlyEnded = showMetadata.status == ended,
    completeState,
    timeRemaining = remainingDuration
  )
END
```

`caughtUp`, `noReleasedContent`, `unknown`, and `complete` are different.
Incomplete provider hierarchy never becomes a confident success state. Unaired
episodes and hidden specials do not dilute the denominator. An unknown release
timezone/region stays `availabilityUnknown`; it is never compared by coercing a
`LocalDate` to an `Instant`. `timeRemaining` always exposes the known subtotal
and unknown-duration count, so an incomplete sum cannot look exact.

### `PS-TV-002` — Mutate or undo an episode range

```text
FUNCTION previewEpisodeRange(
  showID,
  selection,
  action,
  datePolicy,
  accountNamespace
)
  binding = storeCoordinator.activeBinding()
  REQUIRE binding.accountNamespace == accountNamespace
  show = showStore.require(showID)
  REQUIRE show.accountNamespace == accountNamespace
  episodes = resolveRange(
    showID,
    selection,
    includeSpecials = selection.includeSpecials,
    includeUnaired = selection.includeUnairedExplicitly
  )
  IF action == recordRepeatOccurrence
    REQUIRE datePolicy produces an explicit effective date for every episode
  rows = episodes.map { episode ->
    episodeID = episode.id,
    episodeRevision = episode.revision,
    priorState = episodeProgress.activeState(episode.id),
    effectiveDate =
      datePolicy == episodeAirDate ? episode.airDate :
      datePolicy == oneDate ? selection.date :
      noDate,
    priorOccurrenceIDs = episodeProgress.activeOccurrences(episode.id).ids
  }
  preview = EpisodeRangePreview(
    previewID = UUID(),
    accountNamespace,
    storeBindingID = binding.id,
    storeGeneration = binding.generation,
    showID,
    baseRevision = showProjection.revision(showID),
    action,
    selection,
    datePolicy,
    rows,
    dependencyDigest = digest(rows + selection + datePolicy),
    exactAffectedCount = rows.count,
    issuedAt = clock.now,
    expiresAt = issuedAt + destructivePreviewTTL
  )
  preview = signOperationalPreview(preview)
  previewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION mutateEpisodeRange(previewID, envelope)
  RETURN executeCommand(envelope) {
    preview = previewStore.requireFresh(previewID)
    verifyOperationalPreview(preview, envelope)
    REQUIRE showProjection.revision(preview.showID) == preview.baseRevision
    currentRows = episodeStore.requireAll(preview.rows.episodeIDs).map {
      episodeID,
      episodeRevision,
      priorState = episodeProgress.activeState(episodeID),
      effectiveDate = preview.rows[episodeID].effectiveDate,
      priorOccurrenceIDs = episodeProgress.activeOccurrences(episodeID).ids
    }
    REQUIRE digest(currentRows + preview.selection + preview.datePolicy)
      == preview.dependencyDigest

    events = []
    FOR row IN preview.rows
      events += planEpisodeStateChange(
        stableChildOperationID = hash(envelope.operationID, row.episodeID),
        episodeID = row.episodeID,
        fromState = row.priorState,
        action = preview.action,
        date = row.effectiveDate,
        priorOccurrenceIDs = row.priorOccurrenceIDs,
        repeatOccurrenceKey =
          IF preview.action == recordRepeatOccurrence
          THEN hash(envelope.operationID, row.episodeID, "repeat")
          ELSE none,
        loggable = preview.action in [markWatched, recordRepeatOccurrence]
          AND row.effectiveDate exists
      )

    batch = EpisodeRangeMutationRecorded(
      parentOperationID = envelope.operationID,
      childEventIDs = events.eventIDs,
      previewDigest = preview.digest
    )
    events += batch
    policy = trackingPolicyStore.effectiveForShow(preview.showID)
    cutoff = makeTVAvailabilityCutoff(
      envelope.recordedAt,
      policy.calendarID,
      policy.releaseTimeZone?,
      policy.storefrontRegion?,
      policy.releasePolicyVersion
    )
    RETURN deriveTVProgress(
        preview.showID,
        policy,
        cutoff,
        metadataAsOf = envelope.recordedAt
      ),
      events,
      cloudAndAdapterOutbox(events)
  }
END

FUNCTION undoEpisodeBatch(parentOperationID, envelope)
  RETURN executeCommand(envelope) {
    batch = episodeBatchStore.require(parentOperationID)
    outcomes = []
    reversals = []
    FOR childEvent IN batch.childEvents reverse order
      IF episodeProgress.lastRelevantEvent(childEvent.episodeID) == childEvent.id
        reversals += EpisodeStateChangeReversed(childEvent.id)
        outcomes += reversed
      ELSE
        outcomes += preservedLaterEditWithConflict
    undo = EpisodeRangeUndoRecorded(parentOperationID, outcomes)
    events = reversals + [undo]
    RETURN outcomes, events, cloudAndAdapterOutbox(events)
  }
END
```

Supported actions are `markWatched`, `markUnwatched`, `skip`, `unskip`, and
`changeEffectiveDate`, plus `recordRepeatOccurrence` with an explicit effective
date. A repeat appends a new episode occurrence and never overwrites the prior
play; unwatch reverses only the selected active occurrence or requires an
explicit all-occurrences preview. Watched-without-date affects progress but not
time-based Logbook statistics. Undo reverses only child events from the chosen
bulk action and never erases a later individual edit.

### `PS-TV-003` — Refresh new content

```text
FUNCTION refreshShowEpisodes(showID, providerPayload, envelope)
  providerEnvelope = envelope.withSource(
    providerRefresh(providerPayload.providerID)
  )
  RETURN executeCommand(providerEnvelope) {
    policy = trackingPolicyStore.effectiveForShow(showID)
    cutoff = makeTVAvailabilityCutoff(
      providerEnvelope.recordedAt,
      policy.calendarID,
      policy.releaseTimeZone?,
      policy.storefrontRegion?,
      policy.releasePolicyVersion
    )
    before = deriveTVProgress(
      showID,
      policy,
      cutoff,
      metadataAsOf = providerEnvelope.recordedAt
    )
    snapshot, identityEvents = planImmutableEpisodeSnapshotAndAliases(
      showID,
      providerPayload
    )
    REQUIRE no plan deletes a user completion because an episode disappeared
    after = deriveTVProgressApplying(
      snapshot,
      identityEvents,
      policy,
      cutoff,
      metadataAsOf = providerEnvelope.recordedAt
    )
    events = identityEvents
    localJobs = []

    IF before.caughtUpState == caughtUp AND after.caughtUpState == behind
      newContent = NewContentAvailable(showID, after.newEpisodeIDs)
      events += newContent
      IF userSettings.notifyForNewEpisodes(showID)
        localJobs += durableNotificationReconcileJob(newContent.eventID)

    RETURN after,
      events,
      cloudOutbox(events.filter(isCanonicalIdentityOrUserEvent)) + localJobs
  }
END
```

The Enjoying projection explains that new provider content caused resurfacing;
provider snapshots remain replaceable and sync only where licensing and cache
policy allow.

## Podcast Player

Podcast subscription, queue, playback, archive, download, and Logbook state are
independent axes.

### `PS-PLAYER-001` — Follow a catalog or RSS podcast

```text
FUNCTION followPodcast(source, destination, envelope)
  preflight = reserveCommandPreflight(envelope)
  IF preflight is Failure RETURN preflight
  IF preflight is committed
    reconciliation = reconcileDeviceCredentialReceipt(preflight.result)
    RETURN Success(preflight.result.withDeviceReconciliation(reconciliation))
  envelope = preflight.reservedEnvelope
  attemptID = envelope.operationID
  deviceBindingReceiptID = deterministicDeviceReceiptID(
    attemptID,
    "podcast-feed-credential"
  )
  credentialRef = none
  derivedCredentialRefs = []
  canonicalCommitted = false

  TRY
    initialLocator = feedCredentialPolicy.partitionInitialLocatorWithoutNetwork(
      source
    )
    REQUIRE initialLocator.scheme == https OR
      (explicitLocalTestingPolicy AND initialLocator.containsNoCredential)
    credentialRef =
      IF initialLocator.containsSensitiveUserInfoQueryOrPath
      THEN keychain.storeTemporary(
        initialLocator.completeFetchDescriptor,
        ownerAttemptID = attemptID,
        expiresAt = clock.now + feedCredentialClaimTTL
      )
      ELSE none
    feed = podcastFeedResolver.fetchAndValidateWithoutLocalWrites(
      fetchDescriptor = initialLocator.completeFetchDescriptor,
      beforeEveryRedirect = { redirect ->
        REQUIRE redirect.scheme == https OR
          (explicitLocalTestingPolicy AND redirect.containsNoCredential)
        REQUIRE redirect count, origin changes, and response bytes remain bounded
        NEVER forward userinfo/auth headers across origin without an explicit
          validated private-feed redirect policy
      },
      redactLocatorFromCachesLogsAndDiagnostics = true
    )
    operationLedger.renewPreflightLease(attemptID)
    REQUIRE feed response size and redirects within safety limits
    REQUIRE feed is valid RSS/Atom with a stable title or explicit confirmation
    locator = feedCredentialPolicy.partition(feed.finalURL, feed.redirectChain)
    IF locator.containsSensitiveUserInfoQueryOrPath
      credentialRef = keychain.upsertTemporaryForAttempt(
        credentialRef,
        locator.completeFetchDescriptor,
        ownerAttemptID = attemptID,
        expiresAt = clock.now + feedCredentialClaimTTL
      )
    safeIdentityClaim =
      IF credentialRef exists
      THEN OpaquePrivateFeedClaim(
        stableHMAC(locator.completeFetchDescriptor),
        safeDisplayHost = locator.nonsecretHost
      )
      ELSE PublicFeedURL(locator.canonicalPublicURL)
    derivedPartition = feedCredentialPolicy.partitionEveryDerivedLocator(
      feed.entries.enclosuresAndLinks + feed.chapterAndTranscriptLocators +
        feed.showNoteAndArtworkLinks,
      ownerAttemptID = attemptID,
      temporaryKeychainExpiry = clock.now + feedCredentialClaimTTL,
      signedOrExpiringLocatorPolicy = cacheOnlyOpaqueClaim
    )
    derivedCredentialRefs = derivedPartition.temporaryCredentialRefs
    deviceCredentialLedger.prepareTemporaryBinding(
      deviceBindingReceiptID,
      ownerAttemptID = attemptID,
      rawKeychainRefs = compact([credentialRef] + derivedCredentialRefs),
      accountNamespace = envelope.accountNamespace,
      storeBindingID = envelope.storeBindingID,
      storeGeneration = envelope.storeGeneration,
      expiresAt = clock.now + feedCredentialClaimTTL
    )
    safeFeed = feed.replacingEveryLocatorWith(
      root = safeIdentityClaim,
      derived = derivedPartition.safePublicURLsOrOpaqueClaims
    )

    result = executeCommand(envelope) {
      identity = podcastIdentityResolver.resolve(
      feedIdentityClaim = safeIdentityClaim,
      historicalRedirectClaims = locator.safeRedirectClaims,
      catalogClaims = feed.catalogIDs
    )

      show = getOrCreatePodcastShow(identity, feed.metadata)
      subscription = ensureSubscription(show.id)
      apply destination as optional Pile or regular-list placement,
        never as subscription ownership

      policy = inheritedPodcastPolicy(globalSettings, show.overrides)
      snapshot = storeValidatedFeedSnapshot(
        safeFeed,
        rawDigest = digest(safeFeed)
      )
      event = PodcastFollowed(
        show.id,
        subscription.id,
        safeIdentityClaim,
        credentialRequiredOnOtherDevices =
          credentialRef exists OR derivedCredentialRefs is not empty,
        snapshot.id
      )
      ingestJob = durableJob(
        key = hash("ingest-feed", show.id, snapshot.rawDigest, policy.version),
        payload = IngestPodcastFeed(
          show.id,
          snapshot.id,
          policy.version,
          envelope.accountNamespace,
          envelope.storeBindingID,
          envelope.storeGeneration
        )
      )
      receipt = FollowPodcastReceipt(
        subscriptionID = subscription.id,
        feedSnapshotID = snapshot.id,
        deviceBindingReceiptID =
          IF credentialRef exists OR derivedCredentialRefs is not empty
          THEN deviceBindingReceiptID
          ELSE none,
        claimRequired = credentialRef exists OR derivedCredentialRefs is not empty
      )
      RETURN receipt, [event], cloudOutbox(event) + [ingestJob]
    }
    IF result is Success
      canonicalCommitted = true
    IF result is Success AND result.claimRequired
      REQUIRE result.deviceBindingReceiptID == deviceBindingReceiptID
      deviceCredentialLedger.claimTemporaryBinding(
        deviceBindingReceiptID,
        expectedAttemptID = attemptID,
        subscriptionID = result.subscriptionID
      )
      RETURN Success(result.withClaimRequired(false))
    RETURN result
  CATCH error
    failure = classify(error)
    operationLedger.recordFailedAttemptIfLeaseOwner(
      envelope.preflightReservation,
      failure,
      inSeparateOperationalTransaction = true
    )
    RETURN Failure(failure)
  FINALLY
    IF canonicalCommitted == false
      deviceCredentialLedger.deleteAttemptIfOwned(attemptID)
      keychain.deleteTemporarySetIfOwnedByAttempt(
        compact([credentialRef] + derivedCredentialRefs),
        attemptID
      )
END

ON launch and periodically for podcast credential receipts
  claim an attempt-owned temporary binding only when a committed
    FollowPodcastReceipt names the same opaque deviceBindingReceiptID and its
    subscription still exists in the same account/store binding
  if the Keychain item is missing, keep the subscription and mark private-feed
    reauthentication required; never guess, refetch publicly, or expose locator
  delete expired bindings only when no committed receipt or active subscription
    owns them; raw Keychain references remain device-local operational state

FUNCTION rebindPrivateFeedCredential(
  subscriptionID,
  suppliedPrivateLocator,
  expectedSubscriptionRevision,
  envelope
)
  preflight = reserveCommandPreflight(envelope)
  IF preflight is Failure RETURN preflight
  IF preflight is committed
    RETURN reconcileDeviceCredentialReceipt(preflight.result)
  envelope = preflight.reservedEnvelope
  attemptID = envelope.operationID
  tempRef = none
  TRY
    subscription = subscriptionStore.requireActive(subscriptionID)
    REQUIRE subscription.revision == expectedSubscriptionRevision
    REQUIRE subscription.feedIdentity is OpaquePrivateFeedClaim
    partition = feedCredentialPolicy.partitionInitialLocatorWithoutNetwork(
      suppliedPrivateLocator
    )
    REQUIRE partition contains a reusable credential and safe scheme/policy
    tempRef = keychain.storeTemporary(
      partition.completeFetchDescriptor,
      ownerAttemptID = attemptID,
      expiresAt = clock.now + feedCredentialClaimTTL
    )
    probe = podcastFeedResolver.fetchAndValidateWithoutLocalWrites(
      partition.completeFetchDescriptor,
      same redirect/origin/byte limits as followPodcast,
      redactLocatorFromCachesLogsAndDiagnostics = true
    )
    proof = podcastIdentityResolver.proveExistingPrivateFeed(
      existingShowID = subscription.showID,
      existingOpaqueClaim = subscription.feedIdentity,
      historicalSafeRedirectClaims = podcastShowStore.safeClaims(subscription.showID),
      candidateFeed = probe with every locator removed,
      require stable catalog/feed identity or explicit reviewed identity evidence;
        title similarity alone is insufficient
    )
    REQUIRE proof.exactExistingShowAndSubscriptionMatch
    bindingReceiptID = deterministicDeviceReceiptID(
      attemptID,
      "private-feed-rebind"
    )
    deviceCredentialLedger.prepareTemporaryBinding(
      bindingReceiptID,
      ownerAttemptID = attemptID,
      rawKeychainRefs = [tempRef],
      exact subscription/account/store binding and expected credential generation,
      proofDigest = proof.digest,
      expiresAt = clock.now + feedCredentialClaimTTL
    )
    result = executeCommand(envelope) {
      REQUIRE subscription is still active at expectedSubscriptionRevision
      REQUIRE its opaque feed identity still matches proof.existingClaimDigest
      rebound = DevicePrivateFeedCredentialRebound(
        subscriptionID,
        bindingReceiptID,
        previousCredentialGeneration = subscription.deviceCredentialGeneration,
        nextCredentialGeneration = previous + 1,
        proofDigest = proof.digest,
        scope = deviceOperational
      )
      refresh = durableDeviceJob(
        key = hash(rebound.eventID, "refresh-private-feed"),
        payload = RefreshExistingPrivateFeed(
          subscriptionID,
          expectedCredentialGeneration = rebound.nextCredentialGeneration
        )
      )
      RETURN PrivateFeedRelinkReceipt(subscriptionID, bindingReceiptID),
        [rebound],
        [refresh]
    }
    IF result is Success
      deviceCredentialLedger.claimTemporaryBinding(
        bindingReceiptID,
        expectedAttemptID = attemptID,
        subscriptionID,
        replaceOnlyPriorBindingForSameSubscription = true
      )
      RETURN Success(result.withClaimReconciled)
    RETURN result
  FINALLY
    keychain.deleteTemporaryIfOwnedByAttempt(tempRef, attemptID)
    deviceCredentialLedger.deleteAttemptIfUnclaimedAndOwned(attemptID)
END

FUNCTION unfollowPodcast(showID, queueChoice, envelope)
  RETURN executeCommand(envelope) {
    subscription = subscriptionStore.requireActive(showID)
    REQUIRE queueChoice in [keepQueue, removeUnplayedQueueEntries]
    event = PodcastUnfollowed(
      showID,
      subscription.id,
      queueChoice,
      occurredAt = envelope.occurredAt
    )
    queueEvents =
      IF queueChoice == removeUnplayedQueueEntries
      THEN planQueueRemoval(showID, onlyUnplayed = true)
      ELSE []
    events = [event] + queueEvents
    credentialCleanup = durableDeviceJob(
      key = hash(event.eventID, "remove-feed-credentials"),
      payload = RemoveCredentialBindingAfterCommit(
        subscription.id,
        onlyIfNoActiveOwnerReferencesCredential = true
      )
    )
    RETURN unfollowSummary,
      events,
      cloudOutbox(events) + [credentialCleanup]
  }
END

FUNCTION beginPodcastOPMLImport(suppliedFile, envelope)
  RETURN beginImport(
    sourceType = podcastOPML,
    suppliedFile,
    envelope.withCanonicalCommandType("beginPodcastOPMLImport")
  )
END

PODCAST_OPML_ADAPTER conforms to `PS-IMPORT-001` through `PS-IMPORT-004`:
  parsing enforces bounded XML bytes, element/depth/count limits, UTF encoding,
    no DTD/entity expansion, and HTTPS feed locators; an HTTP locator is an
    explicit row error unless credential-free local testing policy applies
  before artifact claim, the adapter partitions every sensitive locator into a
    temporary Keychain item and a structurally lossless opaque claim; the
    policy-safe ImportArtifact retains nonsecret source structure, safe/original
    digests, and a redaction manifest but never reusable credentials
  normalization resolves only safe public URLs or opaque private-feed claims;
    temporary Keychain items are owned by (ImportSession, ImportRow), expire,
    and have crash cleanup
  matching may fetch/validate a feed into isolated bounded staging without
    canonical writes; offline/unreachable/private-auth failures remain row-level
    review or retry outcomes with exact counts
  the prepared write set creates normal PodcastFollowed/subscription events
    only from validated snapshots and claims any temporary credential to the
    resulting subscription in a durable post-publication job
  cancel, rollback, failure, and expiry delete unclaimed temporary credentials
    and staging; rollback follows ImportMutation base-revision rules and never
    deletes later playback, queue, note, or history edits
END

FUNCTION exportPodcastOPML()
  subscriptions = subscriptionStore.allActiveStableOrder()
  output = protectedTemporaryFile()
  counts = { exported: 0, excludedPrivate: 0, missingCredential: 0 }
  STREAM valid OPML with one outline per active subscription
    public feed -> canonical public URL
    private feed -> omit reusable locator, increment excludedPrivate, and add a
      safe re-entry-required row to the separate report
    private feed whose opaque claim lost its Keychain item -> increment
      missingCredential and add a safe recovery row
  VERIFY XML parses, exported count matches public outlines, and no credential,
    query token, userinfo, note, history, queue, or playback field appears
  RETURN output plus exact counts and per-row safe recovery report
END
```

Private RSS credentials are stored in Keychain and referenced by an opaque
credential ID. They never enter CloudKit, logs, backups, or exports.
Unfollow stops feed policy work but preserves episodes, playback position,
downloads until separately removed, authored notes, and Logbook history.
Network resolution occurs before the short local transaction. Episode ingest
and automatic queue insertion run as a resumable idempotent job keyed by the
validated feed snapshot, so a slow or large feed cannot hold the store open.
On launch, claim any temporary feed credential referenced by a subscription and
delete expired unclaimed entries; cloud events, exports, logs, and diagnostics
contain only the safe public URL or opaque private-feed claim.

### `PS-PLAYER-002` — Resolve episode identity

```text
FUNCTION planEpisodeIdentity(showID, feedEntry) -> EpisodeIdentityPlan
  canonicalEntry = canonicalizeBoundedFeedEntry(feedEntry)
  REQUIRE every locator in canonicalEntry is a validated public URL or opaque
    Keychain-backed claim; reusable/expiring secret URLs are never identity
  feedEntryDigest = digest(canonicalEntry)
  claims = [
    scopedGUID(showID, canonicalEntry.guid),
    normalizedEnclosureURL(canonicalEntry.enclosureURL),
    tuple(
      showID,
      canonicalEntry.normalizedTitle,
      canonicalEntry.publishedAt,
      canonicalEntry.duration
    )
  ]

  exact = find active claim in priority order
  IF exact exists
    RETURN reuse(
      exact.episodeID,
      aliasesToAdd = claims absent from the episode,
      expectedRevision = exact.episodeRevision,
      sourceDigest = feedEntryDigest
    )

  fuzzy = rankEpisodeCandidatesWithinShow(showID, canonicalEntry)
  IF fuzzy.topScore >= strictEpisodeThreshold
    candidateEpisodeIDs = fuzzy.candidates.map(episodeID)
    candidateRevisionVector = episodeStore.revisionVector(candidateEpisodeIDs)
    RETURN needsReview(
      signedReviewToken = identityReviewSigner.sign(
        showID,
        feedEntryDigest,
        candidateEpisodeIDs,
        candidateRevisionVector,
        expiresAt = shortReviewExpiry
      )
    )

  RETURN create(
    episodeID = deterministicEntityID(
      showID,
      canonicalFeedEntryIdentity(canonicalEntry)
    ),
    claims,
    sourceDigest = feedEntryDigest
  )
END

FUNCTION commitEpisodeIdentity(showID, feedEntry, plan, reviewChoice?, envelope)
  RETURN executeCommand(envelope) {
    show = podcastStore.require(showID)
    VALIDATE feedEntry is bounded, sanitized, and belongs to show's feed snapshot

    MATCH plan
      reuse(episodeID, aliasesToAdd, expectedRevision):
        episode = episodeStore.require(episodeID)
        REQUIRE episode.showID == showID
        REQUIRE episode.revision == expectedRevision OR recompute plan
        event = PodcastEpisodeAliasesAdded(
          episodeID,
          onlyValidatedAbsentAliases(aliasesToAdd),
          sourceDigest = plan.sourceDigest
        )
      needsReview(reviewToken):
        review = identityReviewSigner.verifyValid(reviewToken)
        REQUIRE review.feedEntryDigest
          == digest(canonicalizeBoundedFeedEntry(feedEntry))
        REQUIRE review.candidateRevisionVector is current
        REQUIRE reviewChoice is keepSeparate OR mergeInto(candidateEpisodeID)
        IF reviewChoice is mergeInto(candidateEpisodeID)
          REQUIRE candidateEpisodeID in review.candidateEpisodeIDs
        event =
          IF reviewChoice == keepSeparate
          THEN PodcastEpisodeCreated(
            deterministicEntityID(envelope.operationID),
            showID,
            feedEntry,
            decisionReceipt = reviewToken
          )
          ELSE PodcastEpisodeAliasesAdded(
            reviewChoice.episodeID,
            validatedClaims(feedEntry),
            decisionReceipt = reviewToken
          )
      create(episodeID, claims, sourceDigest):
        REQUIRE no exact active claim now exists OR recompute plan
        event = PodcastEpisodeCreated(
          episodeID,
          showID,
          feedEntry,
          validatedClaims = claims,
          sourceDigest
        )

    RETURN episodeProjection.applying(event), [event], cloudOutbox(event)
  }
END
```

Identity planning is read-only. Alias insertion and episode creation occur only
inside the idempotent command, with a current revision or signed review receipt;
feed parsing can therefore be retried without mutating canonical state.

### `PS-PLAYER-003` — Ingest episode chapters, notes, and transcripts safely

```text
FUNCTION ingestEpisodeSupplementalContent(episodeID, feedEntry, envelope)
  preflight = reserveCommandPreflight(envelope)
  IF preflight is Failure RETURN preflight
  IF preflight is committed RETURN Success(preflight.result)
  envelope = preflight.reservedEnvelope
  REQUIRE every feedEntry locator is public-safe or an opaque local claim
  TRY
    chapterPayload =
      IF feedEntry.inlineChapters exists
      THEN feedEntry.inlineChapters
      ELSE fetchBoundedChapterDocumentWithoutLocalWrites(
        locator = feedCredentialPolicy.resolveForFetchOnThisDevice(
          feedEntry.chapterURL,
          neverLogResolvedLocator = true
        ),
        validateBeforeEveryRedirect = true
      )
    operationLedger.renewPreflightLease(envelope.operationID)
    providerEnvelope = envelope.withSource(podcastFeed)
    RETURN executeCommand(providerEnvelope) {
      episode = episodeStore.require(episodeID)
      showNotes = sanitizeFeedDocument(
        feedEntry.showNotes,
        allowOnlyLocators = publicSafeURL OR opaqueCredentialClaim
      )
      chapters = validateOrderedChapters(chapterPayload)
      transcriptCandidates = feedEntry.transcripts.map {
        REQUIRE supported language tag, MIME type, HTTPS policy, and size limit
        TranscriptReference(
          sourceLocator = publicSafeURL OR opaqueCredentialClaim,
          language,
          format,
          fetchedAt = clock.now,
          cacheAndLicensePolicy
        )
      }
      supplemental = PodcastSupplementalSnapshot(
        episodeID,
        showNotes,
        chapters,
        transcriptCandidates,
        transcriptAvailability =
          transcriptCandidates.isEmpty ? unavailable : available
      )
      event = PodcastSupplementalSnapshotStored(
        episodeID,
        supplemental.id,
        payloadDigest = digest(supplemental)
      )
      RETURN supplemental, [event], []
    }
  CATCH error before executeCommand owns the reservation
    failure = classify(error)
    operationLedger.recordFailedAttemptIfLeaseOwner(
      envelope.preflightReservation,
      failure,
      inSeparateOperationalTransaction = true
    )
    RETURN Failure(failure)
END
```

Remote documents are untrusted, bounded, sanitized, and cache-policy aware.
DownTimed exposes a transcript only when the feed/provider supplies a supported
one; it does not claim or fabricate transcript availability.

### `PS-PLAYER-POLICY-001` — Resolve series, queue, skip, and timer policy

```text
FUNCTION changePodcastPolicy(showID?, patch, envelope)
  RETURN executeCommand(envelope) {
    REQUIRE patch fields are within supported bounds:
      newEpisodeLimit >= 0
      introSkipSeconds >= 0
      outroSkipSeconds >= 0
      seekIntervals within allowed range
      seriesOrder in [oldestFirst, newestFirst, feedOrder]
      newEpisodePlacement in [top, bottom, inherit]
      whenFinished in [addToLogbook, markPlayedOnly, ask, inherit]
      cellularDownloadPolicy in [inherit, wifiOnly, allowCellular]
      autoNext, smartResume, deleteDownloadAfterPlayed, autoDownload,
        onlyPlayDownloaded are explicit tri-state overrides
      playbackSpeed is inherit OR a finite value in supportedPlaybackSpeedRange
    event = PodcastPolicyChanged(scope = showID OR global, typedPatch = patch)
    reconcileJobs = []
    IF patch changes autoDownload, cellularDownloadPolicy, newEpisodeLimit,
      seriesOrder, or newEpisodePlacement
      reconcileJobs += durableJob(
        key = hash(event.eventID, "reconcile-podcast-policy"),
        payload = ReconcilePodcastQueueAndDownloadsAfterCommit(
          scope = showID OR global,
          causalEventID = event.eventID
        )
      )
    RETURN effectivePodcastPolicyApplying(event),
      [event],
      cloudOutbox(event) + reconcileJobs
  }
END

FUNCTION planFeedQueueInsertion(showID, newlyIngestedEpisodes)
  policy = effectivePodcastPolicy(showID)
  eligible = newlyIngestedEpisodes
    .filter(not archived, not played, matches series policy)
    .sort(policy.seriesOrder)
    .prefix(policy.newEpisodeLimit)
  RETURN idempotent QueueEntry events at policy.newEpisodePlacement
END

FUNCTION planAutomaticDownloads(showID, newlyIngestedEpisodes)
  policy = effectivePodcastPolicy(showID)
  IF policy.autoDownload == false RETURN []
  eligible = applyNewEpisodeLimitAndSeriesPolicy(newlyIngestedEpisodes, policy)
  RETURN eligible.map { episode ->
    durableDeviceJob(
      key = hash("auto-download", episode.id, episode.enclosureRevision,
        policy.generation),
      payload = RequestEpisodeDownload(
        episode.id,
        reason = automaticNewEpisode,
        networkPolicy = policy.cellularDownloadPolicy
      )
    )
  }
END

FUNCTION commitFeedPolicyConsequences(
  showID,
  newlyIngestedEpisodeIDs,
  sourceSnapshotDigest,
  envelope
)
  RETURN executeCommand(envelope) {
    episodes = episodeStore.requireAll(newlyIngestedEpisodeIDs)
    REQUIRE every episode.showID == showID
    queueEvents = planFeedQueueInsertion(showID, episodes)
    downloadJobs = planAutomaticDownloads(showID, episodes)
    RETURN feedPolicySummary,
      queueEvents,
      cloudOutbox(queueEvents) + downloadJobs
  }
END

JOB ingestPodcastFeed(
  showID,
  snapshotID,
  policyVersion,
  expectedAccountNamespace,
  expectedStoreBindingID,
  expectedStoreGeneration
)
  snapshot = feedSnapshotStore.requireSafeValidated(snapshotID)
  REQUIRE snapshot account/store binding matches all expected fields
  REQUIRE storeCoordinator.activeBinding() matches all expected fields
  STREAM parse bounded entries from snapshot; resolve/commit each identity with
    stable child envelopes through `PS-PLAYER-002`
  collectedIDs = exact successfully ingested episode IDs in source order
  CALL commitFeedPolicyConsequences(
    showID,
    collectedIDs,
    snapshot.rawDigest,
    stableChildOperationEnvelope(
      parentID = snapshotID,
      childKey = "feed-policy:" + policyVersion,
      accountNamespace = expectedAccountNamespace,
      storeBindingID = expectedStoreBindingID,
      storeGeneration = expectedStoreGeneration
    )
  )
  RECONCILE parsed, created, reused, review-needed, invalid, and failed counts
END

JOB reconcilePodcastQueueAndDownloads(
  scope,
  causalEventID,
  expectedAccountNamespace,
  expectedStoreBindingID,
  expectedStoreGeneration
)
  REQUIRE storeCoordinator.activeBinding() matches all expected fields
  episodes = episodeStore.eligibleForPolicyScope(scope)
  CALL commitFeedPolicyConsequences(
    showID for each scoped batch,
    episode IDs in stable order,
    sourceSnapshotDigest = hash(causalEventID, policy generation),
    stableChildOperationEnvelope(
      parentID = causalEventID,
      childKey = "policy-reconcile:" + batchKey,
      accountNamespace = expectedAccountNamespace,
      storeBindingID = expectedStoreBindingID,
      storeGeneration = expectedStoreGeneration
    )
  )
END

FUNCTION authorizePlayableSource(episodeID, deviceID) -> PlayableSourceAuthorization
  episode = episodeStore.require(episodeID)
  policy = effectivePodcastPolicy(episode.showID)
  downloaded = downloadStore.verifiedManagedAsset(deviceID, episodeID)
  IF policy.onlyPlayDownloaded
    IF downloaded is absent
      RETURN Failure(Offline(
        "only downloaded episodes may play",
        recovery = requestEpisodeDownload
      ))
    RETURN downloadedAsset(downloaded.id, policy.generation)
  IF downloaded exists
    RETURN downloadedAsset(downloaded.id, policy.generation)
  streamClaim = feedLocatorResolver.requireSafePlayableClaim(episode.enclosureClaim)
  RETURN stream(streamClaim, policy.generation)
END

FUNCTION planAutomaticNext(finishedEpisodeID, queueSnapshot)
  finishedEpisode = episodeStore.require(finishedEpisodeID)
  policy = effectivePodcastPolicy(finishedEpisode.showID)
  IF policy.autoNext == false RETURN none
  candidate = first valid unplayed queue entry after finished episode
    for which authorizePlayableSource(candidate.id, deviceID) succeeds
    OR next eligible series episode under policy.seriesOrder for which
      authorizePlayableSource(candidate.id, deviceID) succeeds
  IF candidate absent RETURN none
  authorization = authorizePlayableSource(candidate.id, deviceID).value
  RETURN QueueCurrentAdvanced(candidate.id),
         deviceJob(LoadPlayerAfterCommit(candidate.id, authorization))
END

JOB loadPlayerAfterCommit(episodeID, authorization)
  current = authorizePlayableSource(episodeID, deviceID)
  IF current is Failure
    RECORD truthful device-local player failure with download/retry recovery
    RETURN without opening audio
  REQUIRE current.policyGeneration == authorization.policyGeneration
    OR re-authorize and use only the current permitted source
  OPEN only current authorized managed asset or safe stream claim
END
```

Changing limits never deletes episode identity, playback history, notes, or a
manually queued episode. Automatic next is planned in the completion
transaction and audio starts only after commit.

### `PS-PLAYER-RESUME-001` — Smart Resume, intro/outro, and sleep timer

```text
FUNCTION computeResumePosition(episodeID, savedSourcePosition, awayDuration, playbackContext)
  episode = episodeStore.require(episodeID)
  policy = effectivePodcastPolicy(episode.showID)
  position = clamp(savedSourcePosition, 0, episode.sourceDuration)
  IF policy.smartResume
    rewind = smartResumePolicy.rewindFor(awayDuration)
    position = nearestSafeSpeechBoundaryAtOrBefore(position - rewind)
  IF playbackContext.isFirstStart
    position = max(position, policy.introSkipSeconds)
  RETURN source-media position; never cross a completed chapter boundary
         without an explicit seek
END

FUNCTION evaluateOutroAndCompletion(episodeID, sourcePosition, trigger)
  episode = episodeStore.require(episodeID)
  sourceDuration = episode.currentSourceDuration
  policy = effectivePodcastPolicy(episode.showID)
  outroBoundary = max(0, sourceDuration - policy.outroSkipSeconds)
  IF trigger == automaticOutroSkip AND sourcePosition >= outroBoundary
    jump presentation to sourceDuration
    RETURN completionCandidate(reason = configuredOutroSkip)
  RETURN playbackCompletionPolicy.evaluate(trigger, sourcePosition)
END

FUNCTION setSleepTimer(episodeID, mode, envelope)
  REQUIRE mode is wallClockDuration | sourceMediaDuration | endOfChapter
  RETURN executeCommand(envelope) {
    episode = episodeStore.require(episodeID)
    state = playbackStore.requireOrCreate(episodeID)
    event = DeviceSleepTimerSet(
      deviceID,
      episodeID,
      sourcePosition = state.position,
      createdAt = envelope.occurredAt,
      mode
    )
    job = durableDeviceJob(
      key = hash(event.eventID, "sleep-timer"),
      payload = ArmSleepTimerAfterCommit(event.eventID)
    )
    RETURN sleepTimerProjection.applying(event), [event], [job]
  }
END

FUNCTION cancelSleepTimer(reason, envelope)
  RETURN executeCommand(envelope) {
    timer = sleepTimerStore.requireActive(deviceID)
    event = DeviceSleepTimerCancelled(timer.id, reason)
    job = durableDeviceJob(
      key = hash(event.eventID, "disarm-sleep-timer"),
      payload = DisarmSleepTimerAfterCommit(timer.id)
    )
    RETURN inactiveTimerProjection, [event], [job]
  }
END
```

Smart Resume and intro/outro behavior use source-media time. A sleep timer
expiry issues a typed Pause command through the same player command gateway.
Episode, route, or account changes cancel or migrate it only under explicit
policy. Device timer events and jobs never enter cloud or adapter outboxes, and
timer expiry never marks an episode played or writes Logbook history.

### `PS-PLAYER-REMOTE-001` — Reconcile Now Playing and CarPlay commands

```text
FUNCTION handleRemotePlayerCommand(command, source, envelope)
  REQUIRE source in [lockScreen, headphones, CarPlay, Siri]
  MAP play, pause, seek, skipInterval, next, previous, chapter, queue action
    to the same typed player/queue command used in-app
  REQUIRE target belongs to current account namespace and privacy projection
  EXECUTE `executePlayerCommand` or `mutateQueue` through commandGateway with
    source and source-media position
  ON success update Now Playing/CarPlay projection from committed player state
  ON stale target clear remote projection and offer safe app handoff
  NEVER expose notes, ratings, Planner data, hidden spoilers, or conflicts
END
```

Remote surfaces never maintain a second queue or playback truth.

### `PS-QUEUE-001` — Manage queues, dispositions, and playlists

```text
FUNCTION mutateQueue(queueID, episodeIDs, action, envelope)
  RETURN executeCommand(envelope) {
    queue = queueStore.require(queueID)
    REQUIRE queue.revision == action.baseRevision
    episodes = episodeStore.requireAll(episodeIDs)
    localJobs = []
    childEvents = []

    REQUIRE action in [
      addTop, addBottom, reorder, remove, skip, unskip,
      archive, unarchive, playNow, markPlayed
    ]
    MATCH action
      addTop:
        create absent QueueEntries using fractional ranks before first
      addBottom:
        create absent QueueEntries using ranks after last
      reorder(afterID, beforeID):
        REQUIRE exactly one episodeID
        validate neighbors belong to queue and are adjacent without moving entry
        assign deterministic fractional rank
      remove:
        remove only active QueueEntries; preserve episode and playback owners
      skip:
        mark queue disposition skipped
        DO NOT mark playback as played
      unskip(destination):
        REQUIRE destination in [queueTop, queueBottom, noQueue]
        reverse active skipped disposition and optionally create queue placement
      archive:
        mark archive state archived
        remove active queue entry
        DO NOT create a LogEvent
      unarchive(destination):
        REQUIRE destination in [queueTop, queueBottom, noQueue]
        reverse active archive disposition and optionally create queue placement
      playNow:
        REQUIRE exactly one episodeID
        authorization = authorizePlayableSource(episodeIDs.one, deviceID)
        IF authorization is Failure RETURN authorization
        ensure queue entry and set it current
        localJobs += OutboxOperation(
          outboxID = hash(envelope.operationID, "load-player", episodeIDs.one),
          destination = deviceJob,
          payload = LoadPlayerAfterCommit(
            episodeIDs.one,
            authorization.value
          )
        )
      markPlayed(effectiveDate, logChoicesByEpisode, repeatChoicesByEpisode):
        REQUIRE effectiveDate has valid date semantics
        FOR episode IN episodes stable episodeID order
          policy = effectivePodcastPolicy(episode.showID)
          logChoice = resolveExplicitPodcastLogChoice(
            policy.whenFinished,
            logChoicesByEpisode[episode.id]
          )
          IF playbackProjection.isPlayed(episode.id)
            REQUIRE repeatChoicesByEpisode[episode.id]
              == createDistinctPlayedOccurrence
          childEvents += planExplicitEpisodePlayed(
            episode.id,
            effectiveDate,
            logChoice,
            repeatChoice = repeatChoicesByEpisode[episode.id],
            semanticChildKey = "mark-played:" + episode.id
          )

    event = PodcastQueueChanged(queueID, episodeIDs, action)
    events = [event] + childEvents
    RETURN queueAndPlaybackProjection.applying(events),
      events,
      cloudAndAdapterOutbox(events) + localJobs
  }
END


FUNCTION mutatePlaylist(action, envelope)
  RETURN executeCommand(envelope) {
    REQUIRE action is one of:
      create(title, sourceListID?, orderingPolicy)
      rename(playlistID, title, baseRevision)
      changeSource(playlistID, sourceListID?, baseRevision)
      reorder(playlistID, afterID?, beforeID?, baseRevision)
      delete(playlistID, queueDispositionChoice, baseRevision)
    VALIDATE sourceListID refers to an active regular or Smart List when present
    REQUIRE deletion choice in [keepQueueEntriesGlobal, removePlaylistEntries]
    events = playlistPlanner.plan(
      action,
      deterministicID = deterministicEntityID(envelope.operationID)
    )
    REQUIRE events never delete PodcastEpisode, PlaybackState, DownloadAsset,
      PrivateNote, or LogEvent owners
    RETURN playlistProjection.applying(events), events, cloudOutbox(events)
  }
END
```

Audio loading starts only from the durable post-commit device job. A failed
queue transaction therefore cannot begin playback.

### `PS-DOWNLOAD-001` — Download with device-local ownership

```text
FUNCTION requestEpisodeDownload(episodeID, reason, networkPolicy?, envelope)
  RETURN executeCommand(envelope) {
    episode = episodeStore.require(episodeID)
    resolvedNetworkPolicy = networkPolicy
      OR effectivePodcastPolicy(episode.showID).cellularDownloadPolicy
    REQUIRE resolvedNetworkPolicy in [wifiOnly, allowCellular]
    enclosureRevision = episode.currentEnclosureRevision
    event = DeviceDownloadRequested(
      deviceID,
      episodeID,
      enclosureRevision,
      reason,
      networkPolicy = resolvedNetworkPolicy
    )
    job = durableDeviceJob(
      key = hash(event.eventID, "download"),
      payload = DownloadEpisodeAfterCommit(
        event.eventID,
        episodeID,
        enclosureRevision,
        resolvedNetworkPolicy
      )
    )
    RETURN queuedDownloadProjection.applying(event), [event], [job]
  }
END

JOB performEpisodeDownload(job)
  request = downloadStore.requireRequest(job.eventID)
  IF request is cancelled OR superseded RETURN terminalNoOp
  IF request.networkPolicy == wifiOnly AND network.isCellular
    RECORD device-local delivery state waitingForWiFi
    RETURN retryWhenNetworkPolicySatisfied
  IF storage.availableBytes < estimateRequiredBytes(request.episodeID)
    RUN cacheEviction(excluding = currentlyPlaying + pinnedDownloads)
    IF still insufficient
      RECORD Failure(Storage("insufficient_space", recovery = manageStorage))
      RETURN retryOnlyAfterUserRecovery

  TRANSFER into protected temporary file using bounded resume data
  VERIFY content length, supported MIME, and checksum when supplied
  MOVE file atomically into managed cache
  WITH short device-local transaction
    REQUIRE managed file exists and matches verified digest
    MARK DownloadAsset downloaded with relative managed path and digest
    COMPLETE job
  ON retryable failure preserve safe resume data and classify retry
  ON terminal validation failure delete temporary bytes and expose redownload
END

FUNCTION cancelEpisodeDownload(episodeID, enclosureRevision, envelope)
  RETURN executeCommand(envelope) {
    request = downloadStore.requireActiveRequest(
      deviceID, episodeID, enclosureRevision
    )
    event = DeviceDownloadCancelled(request.id)
    job = durableDeviceJob(
      key = hash(event.eventID, "cancel-transfer"),
      payload = CancelTransferAfterCommit(request.id)
    )
    RETURN cancelledDownloadProjection, [event], [job]
  }
END

FUNCTION removeEpisodeDownload(episodeID, removalChoice, envelope)
  RETURN executeCommand(envelope) {
    asset = downloadStore.requireManagedAsset(deviceID, episodeID)
    REQUIRE removalChoice in [removeFileOnly, removeFileAndQueueEntry]
    IF playerStore.currentAssetID == asset.id
      RETURN Failure(Conflict(asset.id, "pause or switch playback before removal"))
    event = DeviceDownloadRemovalRequested(asset.id, removalChoice)
    queueEvents =
      IF removalChoice == removeFileAndQueueEntry
      THEN planQueueRemovalForEpisode(episodeID)
      ELSE []
    events = [event] + queueEvents
    job = durableDeviceJob(
      key = hash(event.eventID, "delete-managed-file"),
      payload = DeleteManagedDownloadAfterCommit(asset.id)
    )
    RETURN removalPendingProjection,
      events,
      cloudOutbox(queueEvents) + [job]
  }
END

JOB deleteManagedDownload(job)
  asset = downloadStore.requireRemovalPending(job.assetID)
  DELETE only the validated managed path inside the application container
  VERIFY the file no longer exists
  MARK device-local DownloadAsset absent and complete job atomically
END
```

Database state never claims `downloaded` unless the managed file exists and
passes validation. Cancellation and removal are durable and idempotent; neither
changes playback progress, played state, notes, history, or the podcast episode
identity. Device download events and jobs never enter cloud or adapter outboxes.

### `PS-PLAYBACK-001` — Persist playback and completion

```text
FUNCTION executePlayerCommand(episodeID?, command, envelope)
  RETURN executeCommand(envelope) {
    targetID = episodeID OR playerStore.currentEpisodeID
    episode = episodeStore.require(targetID)
    REQUIRE episode.accountNamespace == envelope.accountNamespace
    state = playbackStore.requireOrCreate(targetID)
    policy = effectivePodcastPolicy(episode.showID)
    REQUIRE command is one of:
      play(sourcePosition?)
      pause(sourcePosition, reason)
      seek(sourcePosition, intentional)
      skipInterval(sourceSecondsDelta)
      chapter(chapterID)
      next
      previous
      interruptionBegan(sourcePosition, kind)
      interruptionEnded(resumeChoice)
      routeLost(sourcePosition, routeKind)

    MATCH command
      play(sourcePosition?):
        authorization = authorizePlayableSource(targetID, deviceID)
        IF authorization is Failure RETURN authorization
        position = validateSourcePosition(
          sourcePosition OR computeResumePosition(
            targetID,
            state.position,
            awayDuration =
              IF state.lastPausedAt exists
              THEN envelope.occurredAt - state.lastPausedAt
              ELSE zero,
            playbackContext = typedPlaybackContext(
              isFirstStart = state.hasStarted == false,
              currentChapterID = state.currentChapterID
            )
          )
        )
        event = PlaybackStartRequested(targetID, position, envelope.source)
        job = durableDeviceJob(
          hash(event.eventID, "start-audio"),
          StartAudioAfterCommit(targetID, position, authorization.value)
        )
      pause(sourcePosition, reason):
        position = validateSourcePosition(sourcePosition)
        event = PlaybackPauseRequested(targetID, position, reason)
        job = durableDeviceJob(
          hash(event.eventID, "pause-audio"),
          PauseAudioAfterCommit(targetID)
        )
      seek(sourcePosition, intentional):
        REQUIRE intentional is explicit
        position = validateSourcePosition(sourcePosition)
        event = PlaybackSeekRequested(
          targetID,
          fromSourcePosition = state.position,
          toSourcePosition = position,
          intentional
        )
        job = durableDeviceJob(
          hash(event.eventID, "seek-audio"),
          SeekAudioAfterCommit(targetID, position)
        )
      skipInterval(sourceSecondsDelta):
        REQUIRE sourceSecondsDelta is finite and within configured seek bound
        position = clamp(
          state.position + sourceSecondsDelta,
          0,
          episode.currentSourceDuration
        )
        event = PlaybackSeekRequested(
          targetID,
          state.position,
          position,
          intentional = true
        )
        job = durableDeviceJob(
          hash(event.eventID, "skip-interval"),
          SeekAudioAfterCommit(targetID, position)
        )
      chapter(chapterID):
        chapter = supplementalStore.requireChapter(targetID, chapterID)
        event = PlaybackSeekRequested(
          targetID,
          state.position,
          chapter.sourceStart,
          intentional = true
        )
        job = durableDeviceJob(
          hash(event.eventID, "seek-chapter"),
          SeekAudioAfterCommit(targetID, chapter.sourceStart)
        )
      next OR previous:
        candidate = queueNavigator.requireFirstCandidate(
          command,
          targetID,
          where = authorizePlayableSource(candidate.id, deviceID) succeeds
        )
        authorization = authorizePlayableSource(candidate.id, deviceID).value
        event = QueueCurrentAdvanced(
          fromEpisodeID = targetID,
          toEpisodeID = candidate.id,
          reason = command
        )
        job = durableDeviceJob(
          hash(event.eventID, "load-audio"),
          LoadPlayerAfterCommit(candidate.id, authorization)
        )
      interruptionBegan(sourcePosition, kind) OR routeLost(sourcePosition, kind):
        position = validateSourcePosition(sourcePosition)
        event = PlaybackPauseRequested(targetID, position, reason = kind)
        job = durableDeviceJob(
          hash(event.eventID, "pause-interruption"),
          PauseAudioAfterCommit(targetID)
        )
      interruptionEnded(resumeChoice):
        REQUIRE resumeChoice in [resume, stayPaused]
        resumeAuthorization =
          IF resumeChoice == resume
          THEN authorizePlayableSource(targetID, deviceID)
          ELSE none
        IF resumeAuthorization is Failure RETURN resumeAuthorization
        event = PlaybackInterruptionResolved(targetID, resumeChoice)
        job =
          IF resumeChoice == resume
          THEN durableDeviceJob(
            hash(event.eventID, "resume-interruption"),
            StartAudioAfterCommit(
              targetID,
              state.position,
              resumeAuthorization.value
            )
          )
          ELSE none

    RETURN playerProjection.applying(event),
      [event],
      cloudOutbox([event].filter(isPlaybackSyncable)) + compact([job])
  }
END

FUNCTION handlePlaybackEvent(episodeID, playbackEvent, envelope)
  RETURN executeCommand(envelope) {
    episode = episodeStore.require(episodeID)
    state = playbackStore.requireOrCreate(episodeID)
    events = []
    localJobs = []

    MATCH playbackEvent
      started(position, durationRevision):
        events += PlaybackStarted(
          episodeID, position, durationRevision, envelope.occurredAt
        )
      progressed(position, durationRevision, intentionalSeekFlag):
        position = validateSourcePositionAgainstDurationRevision(
          episodeID,
          position,
          durationRevision
        )
        IF intentionalSeekFlag == false
          AND abs(position - state.position) < persistenceThreshold
          RETURN playerProjection, [], []
        events += PlaybackPositionChanged(
          episodeID, position, durationRevision, intentionalSeekFlag
        )
      paused(position):
        events += PlaybackPaused(episodeID, position, envelope.occurredAt)
      ended(position, durationRevision, endReason):
        policy = effectivePodcastPolicy(episode.showID)
        decision = playbackCompletionPolicy.evaluate(
          priorState = state,
          position,
          durationRevision,
          endReason,
          explicitMarkPlayed = playbackEvent.explicitMarkPlayed,
          intentionalSeek = playbackEvent.intentionalSeekFlag
        )
        events += PlaybackEnded(episodeID, position, endReason)

        IF decision.qualifiesAsPlayed
          played = EpisodeMarkedPlayed(episodeID, envelope.occurredAt, decision)
          events += played
          REQUIRE policy.whenFinished != inherit
          IF policy.whenFinished == addToLogbook
            events += ensurePodcastLog(
              episodeID,
              envelope.operationID,
              envelope.occurredAt
            )
          ELSE IF policy.whenFinished == ask
            events += PodcastLogbookDecisionPending(
              episodeID,
              playedEventReference = played,
              safePromptContext = completionSource(endReason),
              semanticChildKey = "logbook-decision"
            )
          IF policy.deleteDownloadAfterPlayed
            localJobs += OutboxOperation(
              outboxID = hash(envelope.operationID, "delete-audio", episodeID),
              destination = deviceJob,
              payload = DeleteCachedAudio(episodeID)
            )
          nextEvent, nextJob = planAutomaticNext(
            episodeID,
            queueProjection.currentSnapshot
          )
          events += compact([nextEvent])
          localJobs += compact([nextJob])
      failed(code):
        events += PlaybackFailed(code, retryable = classify(code))

    RETURN playerProjection,
      events,
      cloudOutbox(events.filter(isPlaybackSyncable)) + localJobs
  }
END


FUNCTION resolvePodcastLogbookDecision(pendingEventID, choice, envelope)
  RETURN executeCommand(envelope) {
    pending = podcastLogDecisionProjection.requireActive(pendingEventID)
    REQUIRE pending.accountNamespace == envelope.accountNamespace
    REQUIRE choice in [addOccurrence, markPlayedOnly]
    resolution = PodcastLogbookDecisionResolved(pendingEventID, choice)
    logEvent =
      IF choice == addOccurrence
      THEN ensurePodcastLog(
        pending.episodeID,
        stableOccurrenceKey = hash(pending.playedEventID, "logbook"),
        occurredAt = pending.playedOccurredAt
      )
      ELSE none
    events = compact([resolution, logEvent])
    RETURN podcastLogDecisionProjection.applying(events),
      events,
      cloudAndAdapterOutbox(events)
  }
END
```

Audio interruption, route change, headphone removal, sleep timer, and CarPlay
are playback commands, not completion. Seeking near the end cannot log an
episode unless the configured completion policy is met or the user explicitly
marks it played. Reaching the end of a buffer, stream failure, or route loss is
not the same as reaching the natural end of the episode.

### `PS-PLAYBACK-002` — Merge playback position

```text
FUNCTION mergePlaybackPosition(base, local, remote) -> MergeResult
  basis = durationResolver.resolveComparableBasis(
    base.durationRevision,
    local.durationRevision,
    remote.durationRevision
  )
  IF basis indicates different enclosure/content identity
    RETURN conflict(durationBasisChanged, choices = [local, remote, restart])

  baseN = translateAndClamp(base, basis, strategy = preserveElapsedSeconds)
  localN = translateAndClamp(local, basis, strategy = preserveElapsedSeconds)
  remoteN = translateAndClamp(remote, basis, strategy = preserveElapsedSeconds)
  ASSERT every normalized position is within 0 ... basis.duration

  IF localN == baseN THEN RETURN remoteN
  IF remoteN == baseN THEN RETURN localN
  IF localN.intentionalSeekBackward AND localN.recordedAt >= remoteN.recordedAt
    RETURN localN
  IF remoteN.intentionalSeekBackward AND remoteN.recordedAt >= localN.recordedAt
    RETURN remoteN
  IF positions differ within smallTolerance
    RETURN newer recorded event on basis
  RETURN conflict(baseN, localN, remoteN, choices = [localN, remoteN])
END
```

Never blindly choose the maximum position; that destroys intentional rewinds.
A duration revision is normalized only when it represents the same audio; a
material enclosure/content change requires an explicit choice.

### `PS-AUDIO-001` — Apply Voice Boost and Trim Silence without corrupting time

```text
FUNCTION configureAudioProcessing(showID?, input, envelope)
  RETURN executeCommand(envelope) {
    REQUIRE input.voiceBoost in [inherit, off, on]
    REQUIRE input.trimSilence in [inherit, off, on]
    event = PodcastAudioPolicyChanged(
      scope = showID OR global,
      voiceBoost = input.voiceBoost,
      trimSilence = input.trimSilence
    )
    RETURN effectiveAudioPolicyApplying(event), [event], cloudOutbox(event)
  }
END

FUNCTION buildPlaybackPipeline(episodeID, deviceCapabilities)
  episode = episodeStore.require(episodeID)
  policy = effectiveAudioPolicy(episode.showID)
  playbackPolicy = effectivePodcastPolicy(episode.showID)
  sourceMedia = audioSourceResolver.open(
    episodeID,
    enclosureRevision = episode.currentEnclosureRevision
  )
  voiceBoost =
    policy.voiceBoost == on AND deviceCapabilities.supportsVoiceProcessing
  trimSilence =
    policy.trimSilence == on AND deviceCapabilities.supportsSilenceAnalysis

  IF a requested effect is unsupported
    expose effectUnavailable with recovery = playWithoutEffect

  pipeline = AudioPipeline(sourceMedia)
  pipeline.setPlaybackRate(playbackPolicy.playbackSpeed)
  IF voiceBoost
    pipeline.add(nonDestructiveVoiceEqualizationAndLeveling)
  IF trimSilence
    pipeline.add(silenceSkipper producing SourceTimeMapping)

  STORE playback position only in source-media time
  MAP displayed elapsed/remaining, chapters, transcript cues, remote commands,
      source-media sleep-timer triggers, and completion thresholds through
      SourceTimeMapping
  KEEP wall-clock listening duration separately for Stats where enabled
  NEVER rewrite downloaded audio bytes or canonical episode duration

  ON thermal, CPU, route, decoder, or analysis failure
    persist current source-media position
    disable only the failed effect for this playback attempt
    continue raw playback when safe and announce the fallback once
    DO NOT mark played, skip a chapter, or advance Logbook state

  RETURN pipeline
END
```

Changing either setting mid-episode rebuilds the pipeline at the same
source-media position. Voice Boost does not alter timeline length; Trim Silence
changes presentation time only, never canonical progress identity.

## Planner

### `PS-PLAN-001` — Create a typed Planner entry

```text
FUNCTION createPlannerEntry(input, envelope)
  stagedAttachments = attachmentService.stageAndValidate(
    input.attachments,
    maxPerFile = 50 MB,
    protection = protectedTemporary,
    stripUnneededMetadata = true
  )
  result = executeCommand(envelope) {
    plannedEntryID = deterministicEntityID(envelope.operationID)
    VALIDATE temporal input using tagged types:
      allDay -> LocalDate or LocalDateRange
      timed -> ZonedInstantRange
      floating -> FloatingLocalDateTime only when explicitly intended

    MATCH input.kind
      task:
        REQUIRE nonempty title
        validate recurrence, priority, dates, location
      note:
        REQUIRE nonempty body or attachment
      event:
        REQUIRE nonempty title and valid date range
      trip:
        REQUIRE event semantics plus optional itinerary/budget containers
      release OR airing:
        REQUIRE nonempty title, typed date semantics, and source provenance
        REQUIRE provider-derived entries route through `PS-RELEASE-001`;
          this path creates only an explicitly manual entry
      deadline:
        REQUIRE nonempty title and typed due date or floating due semantics

    IF input.parentEventID exists
      REQUIRE input.kind == task
      parent = plannerStore.requireActive(input.parentEventID)
      REQUIRE parent.accountNamespace == envelope.accountNamespace
      REQUIRE parent.kind == event
      REQUIRE plannerHierarchy.wouldCreateCycle(parent.id, plannedEntryID) == false

    assets = attachmentStore.claimStagedAssets(stagedAttachments)

    entry = PlannerEntry(
      plannedEntryID,
      typed input,
      assets
    )
    event = PlannerEntryCreated(entry.id, entry.kind)
    reminderEvents = reconcileReminderIntents(entry, input.reminders)

    events = [event] + reminderEvents
    RETURN entry, events, cloudOutbox(events)
  }
  attachmentService.deleteIfUnclaimed(stagedAttachments)
  RETURN result
END

FUNCTION revisePlannerEntry(entryID, patch, baseRevision, envelope)
  stagedAttachments = attachmentService.stageAndValidate(
    patch.addAttachments OR [],
    maxPerFile = 50 MB,
    protection = protectedTemporary,
    stripUnneededMetadata = true
  )
  result = executeCommand(envelope) {
    entry = plannerStore.requireActive(entryID)
    REQUIRE entry.accountNamespace == envelope.accountNamespace
    REQUIRE entry.revision == baseRevision
    REQUIRE patch does not change entry.kind or provider-derived provenance
    REQUIRE recurring occurrence-scope edits route through `PS-PLAN-002`
    typedPatch = plannerValidator.validatePatch(
      entry,
      title, body, tagged date/time, location, linked LibraryItem,
      priority, recurrenceSeriesDefinition, lifecycle-neutral fields
    )
    parentEventReferenceChange = unchanged
    IF patch.parentEventID changes
      IF patch.parentEventID exists
        REQUIRE entry.kind == task
        parent = plannerStore.requireActive(patch.parentEventID)
        REQUIRE parent.accountNamespace == envelope.accountNamespace
        REQUIRE parent.kind == event
        REQUIRE plannerHierarchy.wouldCreateCycle(parent.id, entry.id) == false
        parentEventReferenceChange = set(parent.id)
      ELSE
        REQUIRE explicit detachFromEvent choice
        parentEventReferenceChange = clear
    typedPatch = typedPatch.including(parentEventReferenceChange)
    addedAssets = attachmentStore.claimStagedAssets(stagedAttachments)
    removedAssetIDs = validateOwnedAssetRemovals(
      entryID,
      patch.removeAttachmentIDs
    )
    entryEvent = PlannerEntryRevised(
      entryID,
      typedPatch,
      addedAssets,
      removedAssetIDs,
      previousRevision = baseRevision
    )
    reminderEvents = reconcileReminderIntentPatch(
      entry,
      patch.reminderChanges,
      causalEvent = entryEvent
    )
    events = [entryEvent] + reminderEvents
    RETURN plannerProjection.applying(events),
      events,
      cloudOutbox(events) + [durableReminderReconcileJob(entryEvent.eventID)]
  }
  attachmentService.deleteIfUnclaimed(stagedAttachments)
  RETURN result
END
```

### `PS-PLAN-002` — Expand recurrence without unstable identities

```text
FUNCTION occurrences(definition, window) -> [Occurrence]
  generations = recurrenceStore.generationsCovering(
    definition.lineageID,
    window,
    excludeSupersededCoverage = true
  )
  expanded = []
  FOR generation IN generations in effective-range order
    rows = recurrenceEngine.expand(
      rule = generation.rule,
      start = generation.anchor,
      calendar = definition.calendar,
      timeZonePolicy = definition.timeZonePolicy,
      excluding = generation.deletedOccurrenceKeys,
      applying = generation.overrides
    )
    FOR row IN rows
      identityKey = recurrenceStore.carryoverKey(
        definition.lineageID,
        generation.id,
        row.localKey
      ) OR generation.identityKeyFor(row)
      row.occurrenceID = hash(definition.lineageID, identityKey)
      expanded += row
  REQUIRE expanded has no duplicate occurrenceID
  RETURN expanded
END

FUNCTION previewRecurrenceEdit(
  seriesID,
  occurrenceKey,
  scope,
  proposedPatch,
  accountNamespace
)
  binding = storeCoordinator.activeBinding()
  REQUIRE binding.accountNamespace == accountNamespace
  REQUIRE scope in [thisOccurrence, thisAndFuture, entireSeries]
  series = recurrenceStore.requireActive(seriesID)
  REQUIRE series.accountNamespace == accountNamespace
  impact = recurrenceEditor.preview(
    seriesID,
    occurrenceKey,
    scope,
    proposedPatch,
    includeExactOccurrenceIDsAndCount = true,
    includeDSTAndTimeZoneChanges = true,
    includeReminderAndLogbookConsequences = true
  )
  preview = RecurrenceEditPreview(
    previewID = UUID(),
    accountNamespace,
    storeBindingID = binding.id,
    storeGeneration = binding.generation,
    seriesID,
    seriesRevision = series.revision,
    occurrenceKey,
    scope,
    validatedPatch = impact.validatedPatch,
    affectedOccurrenceIDs = impact.affectedOccurrenceIDs,
    dependencyDigest = impact.dependencyDigest,
    exactAffectedCount = impact.affectedOccurrenceIDs.count,
    visibleDiff = impact.visibleDiff,
    issuedAt = clock.now,
    expiresAt = issuedAt + destructivePreviewTTL
  )
  preview = signOperationalPreview(preview)
  previewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION commitRecurrenceEdit(previewID, envelope)
  RETURN executeCommand(envelope) {
    preview = previewStore.requireFresh(previewID)
    verifyOperationalPreview(preview, envelope)
    series = recurrenceStore.requireActive(preview.seriesID)
    REQUIRE series.revision == preview.seriesRevision
    REQUIRE recurrenceEditor.currentDependencyDigest(preview)
      == preview.dependencyDigest
    REQUIRE recurrenceEditor.currentAffectedOccurrenceIDs(preview)
      == preview.affectedOccurrenceIDs
    event = recurrenceEditor.planOverrideOrSplit(
      preview,
      preserveLineageID = true,
      onThisAndFutureSplit = {
        close old generation coverage immediately before split occurrence
        create a new generation with the same lineageID and new rule version
        persist an explicit old-to-new OccurrenceIdentityCarryover for every
          surviving affected future occurrence/reminder/log reference
        mark removed old future occurrence IDs superseded, never silently delete
        derive genuinely new occurrence keys from the edit operation plus stable
          semantic child order, never from the new generation ID alone
      }
    )
    reminderEvents = planReminderIntentReconciliation(event)
    events = [event] + reminderEvents
    RETURN recurrenceEditResult,
      events,
      cloudOutbox(events) + [durableReminderReconcileJob(event.eventID)]
  }
END
```

Cancelling the preview writes nothing. A stale series, occurrence set, time
zone/DST interpretation, or reminder dependency requires a new visible preview;
the commit never recomputes a different affected set behind the confirmation.

### `PS-ITINERARY-001` — Mutate a trip itinerary with stable ordering

```text
FUNCTION mutateItinerary(tripID, action, baseRevision, envelope)
  stagedAttachments = attachmentService.stageAndValidate(
    action.attachments OR [],
    protection = protectedTemporary,
    stripUnneededMetadata = true
  )
  result = executeCommand(envelope) {
    trip = tripStore.requireActive(tripID)
    REQUIRE trip.itineraryRevision == baseRevision

    MATCH action
      add(input, afterID?, beforeID?):
        VALIDATE typed local/zoned time and optional location
        REQUIRE insertion neighbors belong to trip and are adjacent
        event = ItineraryItemAdded(
          id = deterministicEntityID(envelope.operationID),
          tripID,
          typed input,
          rank = rankBetweenValidatedNeighbors(afterID, beforeID),
          assets = attachmentStore.claimStagedAssets(stagedAttachments)
        )
      revise(itemID, patch):
        item = trip.requireItineraryItem(itemID)
        event = ItineraryItemRevised(
          itemID,
          validateTypedPatch(patch),
          addedAssets = attachmentStore.claimStagedAssets(stagedAttachments),
          removedAssetIDs = validateOwnedAssetRemovals(itemID, patch)
        )
      reorder(itemID, afterID?, beforeID?):
        event = planValidatedItineraryMove(
          tripID, itemID, afterID, beforeID, baseRevision
        )
      remove(itemID):
        item = trip.requireItineraryItem(itemID)
        event = ItineraryItemRemoved(itemID, recoverable = true)

    RETURN itineraryProjection.applying(event), [event], cloudOutbox(event)
  }
  attachmentService.deleteIfUnclaimed(stagedAttachments)
  RETURN result
END
```

Locations and ordering are Planner-owned. Linking an itinerary item to a
LibraryItem never transfers ownership or changes the LibraryItem lifecycle.

### `PS-PLAN-ENRICH-001` — Add bounded map or weather provider data

```text
FUNCTION refreshPlannerEnrichment(entryID, request, envelope)
  preflight = reserveCommandPreflight(envelope)
  IF preflight is Failure RETURN preflight
  IF preflight is committed RETURN Success(preflight.result)
  envelope = preflight.reservedEnvelope

  TRY
    entrySnapshot = plannerStore.readForProviderRequest(entryID)
    REQUIRE user enabled the provider and request date is within provider horizon
    minimizedRequest = privacyFilter.keepOnlyRequiredLocationDateUnits(
      entrySnapshot,
      omitUnneededPrecisionAndIdentifiers = true
    )
    response = provider.fetchWithoutLocalWrites(minimizedRequest)
    operationLedger.renewPreflightLease(envelope.operationID)
    VALIDATE attribution, units, timestamps, bounds, and response size

    providerEnvelope = envelope.withSource(provider(response.providerID))
    RETURN executeCommand(providerEnvelope) {
      entry = plannerStore.require(entryID)
      IF entry.locationOrDateRevision != entrySnapshot.locationOrDateRevision
        RETURN Failure(Conflict(entryID, "plan changed; refresh enrichment"))
      snapshot = PlannerEnrichmentSnapshot(
        entryID,
        kind = request.map OR request.weather,
        response.normalizedFields,
        provenance = response.provenance,
        fetchedAt = clock.now,
        expiresAt = response.expiry
      )
      event = PlannerEnrichmentStored(entryID, snapshot.id)
      RETURN snapshot, [event], []
    }
  CATCH error before executeCommand owns the reservation
    failure = classify(error)
    operationLedger.recordFailedAttemptIfLeaseOwner(
      envelope.preflightReservation,
      failure,
      inSeparateOperationalTransaction = true
    )
    RETURN Failure(failure)
END
```

Provider denial, offline state, out-of-horizon dates, or missing attribution
leaves the authored plan intact and exposes an unavailable/retry state.

### `PS-EXPENSE-001` — Create, revise, or remove trip money records

```text
FUNCTION mutateExpense(tripID, action, envelope)
  stagedReceipts = attachmentService.stageAndValidate(
    action.receipts OR [],
    protection = protectedTemporary,
    stripUnneededMetadata = true
  )
  result = executeCommand(envelope) {
    trip = tripStore.requireActive(tripID)
    MATCH action
      create(input):
        scenarioID = input.budgetScenarioID
        IF scenarioID exists budgetStore.requireForTrip(scenarioID, tripID)
        money = Money(exactDecimalMinorUnits(input.amount), input.ISOCurrency)
        REQUIRE input.allocationPolicy in [oneTime, perDay, perPerson]
        REQUIRE input.recordKind in [projected, actual]
        REQUIRE input.personCount is a positive integer when
          input.allocationPolicy == perPerson
        applicableRange = expenseDatePolicy.resolveAndValidate(
          input.allocationPolicy,
          input.localDateOrRange,
          trip.localDateRange,
          explicitEntireTripChoice = input.useEntireTripRange
        )
        IF input.itineraryItemID exists
          trip.requireItineraryItem(input.itineraryItemID)
        event = ExpenseCreated(
          deterministicEntityID(envelope.operationID),
          tripID,
          budgetScenarioID = scenarioID,
          money,
          allocationPolicy = input.allocationPolicy,
          personCount = input.personCount,
          recordKind = input.recordKind,
          applicableLocalDateRange = applicableRange,
          paymentMethod = validateOptionalPaymentMethod(input.paymentMethod),
          category = validateExpenseCategory(input.category),
          itineraryItemID = input.itineraryItemID,
          safeNote = sanitizeLocalDocument(input.note),
          receipts = attachmentStore.claimStagedAssets(stagedReceipts)
        )
      revise(expenseID, patch, baseRevision):
        expense = trip.requireExpense(expenseID)
        REQUIRE expense.revision == baseRevision
        IF patch.budgetScenarioID changes
          REQUIRE patch.budgetScenarioID is none OR
            budgetStore.requireForTrip(patch.budgetScenarioID, tripID)
        IF patch.itineraryItemID changes AND patch.itineraryItemID exists
          trip.requireItineraryItem(patch.itineraryItemID)
        validatedPatch = validateExpenseTypedPatch(
          expense,
          patch,
          allowedAllocationPolicies = [oneTime, perDay, perPerson],
          allowedRecordKinds = [projected, actual],
          requirePositivePersonCountForPerPerson = true,
          resolveDatePolicyAgainst = trip.localDateRange,
          preserveExactMoneyAndISOCurrency = true
        )
        event = ExpenseRevised(
          expenseID,
          validatedPatch,
          addedReceipts = attachmentStore.claimStagedAssets(stagedReceipts),
          removedReceiptIDs = validateOwnedAssetRemovals(expenseID, patch)
        )
      remove(expenseID, baseRevision):
        expense = trip.requireExpense(expenseID)
        REQUIRE expense.revision == baseRevision
        event = ExpenseRemoved(expenseID, recoverable = true)

    RETURN expenseProjection.applying(event), [event], cloudOutbox(event)
  }
  attachmentService.deleteIfUnclaimed(stagedReceipts)
  RETURN result
END
```

Different currencies stay separate unless the person explicitly supplies or
accepts a dated conversion-rate snapshot; receipts follow attachment policy.

### `PS-PLAN-LIFECYCLE-001` — Complete, reopen, cancel, archive, or log

```text
FUNCTION changePlannerLifecycle(entryID, action, logChoice, envelope)
  RETURN executeCommand(envelope) {
    entry = plannerStore.require(entryID)
    REQUIRE action valid for entry.kind and current state
    lifecycleEvent = plannerLifecycle.plan(entry, action)
    logEvent =
      IF logChoice == addOccurrence AND action is logEligible
      THEN ensurePlannerLog(
        entryID,
        stableOccurrenceKey = hash(envelope.operationID, entryID),
        occurredAt = action.effectiveTime
      )
      ELSE none
    events = compact([lifecycleEvent, logEvent])
    reminderEvents = planReminderIntentReconciliation(lifecycleEvent)
    events += reminderEvents
    RETURN plannerProjection.applying(events),
      events,
      cloudOutbox(events) + [durableReminderReconcileJob(lifecycleEvent.eventID)]
  }
END
```

Planner completion and Logbook projection are separate explicit events. Reopen
uses a compensating lifecycle event and never deletes the prior occurrence.

### `PS-REMINDER-001` — Keep reminder intent separate from delivery

```text
FUNCTION actOnPlannerReminder(reminderID, action, envelope)
  RETURN executeCommand(envelope) {
    reminder = reminderStore.require(reminderID)
    entry = plannerStore.require(reminder.entryID)
    REQUIRE action is one of:
      openEntry
      dismissDelivery(deliveryID)
      snooze(until)
      reschedule(newTypedDateOrInstant)
      completeEntry(logChoice)
      cancelIntent

    MATCH action
      openEntry:
        RETURN navigationHandoff(entry.id), [], []
      dismissDelivery(deliveryID):
        event = ReminderDeliveryAcknowledged(
          reminderID,
          deliveryID,
          preservesIntent = true
        )
      snooze(until):
        event = ReminderSnoozed(reminderID, validateFutureTypedTime(until))
      reschedule(newTime):
        event = ReminderIntentRescheduled(
          reminderID,
          validateTypedPlannerTime(newTime)
        )
      completeEntry(logChoice):
        events = plannerLifecycle.planCompletionWithExplicitLogChoice(
          entry,
          logChoice,
          childKey = "reminder-complete"
        )
      cancelIntent:
        event = ReminderIntentCancelled(reminderID, recoverable = true)

    IF events is undefined events = [event]
    reconcileJob = durableReminderReconcileJob(
      causalEventIDs = events.map(eventID)
    )
    RETURN reminderAndPlannerProjection.applying(events),
      events,
      cloudOutbox(events) + [reconcileJob]
  }
END

FUNCTION reconcileReminderSchedule(now)
  intents = reminderStore.activeWithin(now .. now + schedulingHorizon)
  authorization = notificationCenter.authorizationStatus()

  IF authorization is denied
    mark delivery cache permissionDenied
    KEEP reminder intents active
    RETURN

  desired = expandRecurringReminderIntents(intents)
  scheduled = notificationCenter.pendingRequests()

  CANCEL scheduled requests absent from desired
  SCHEDULE desired requests absent from scheduled, nearest first
  RECORD each scheduling outcome as cache state, not domain truth
END

RUN after launch, permission change, time-zone change, recurrence edit,
sync merge, and notification delivery
```

### `PS-RELEASE-001` — Ingest provider releases

```text
FUNCTION ingestRelease(contentID, providerRelease, envelope)
  providerEnvelope = envelope.withSource(provider(providerRelease.providerID))
  RETURN executeCommand(providerEnvelope) {
    VALIDATE providerRelease date semantics and provenance
    REQUIRE a provider date-only value remains LocalDate, never UTC midnight
    existing = plannerStore.findDerivedRelease(contentID, providerRelease.kind)
    manual = plannerStore.findManualEquivalent(contentID, providerRelease.kind)

    proposal = immutableDerivedReleaseProposal(providerRelease)
    IF manual exists
      event = ReleaseProposalLinkedWithoutDuplicate(proposal.id, manual.id)
    ELSE IF existing has userPinnedDate or userOverride
      event = ReleaseProviderChangeSuggested(
        existing.id,
        proposal.id,
        keepCurrentUserValue = true
      )
    ELSE
      event = DerivedReleaseUpserted(
        stableID = existing?.id OR deterministicEntityID(contentID, providerRelease.kind),
        proposalID = proposal.id,
        providerRevision = providerRelease.revision
      )

    RETURN releaseProjection.applying(event), [event], []
  }
END
```

### `PS-BUDGET-001` — Manage and compare budget scenarios safely

```text
FUNCTION mutateBudget(tripID, action, envelope)
  RETURN executeCommand(envelope) {
    trip = tripStore.requireActive(tripID)
    REQUIRE trip.accountNamespace == envelope.accountNamespace
    REQUIRE action is one of:
      createScenario(input)
      reviseScenario(scenarioID, patch, baseRevision)
      reorderScenario(scenarioID, afterID?, beforeID?, baseRevision)
      removeScenario(scenarioID, baseRevision, expenseChoice)

    MATCH action
      createScenario(input):
        REQUIRE input.name is nonempty
        limits = validateOptionalLimitsByISOCurrency(input.limits)
        REQUIRE input.warningThresholdBasisPoints is 1 through 9,999
        event = BudgetScenarioCreated(
          deterministicEntityID(envelope.operationID),
          tripID,
          safeName = sanitizePlainText(input.name),
          limits,
          warningThresholdBasisPoints = input.warningThresholdBasisPoints,
          rank = rankAtRequestedPosition(input.position)
        )
      reviseScenario(scenarioID, patch, baseRevision):
        scenario = budgetStore.requireForTrip(scenarioID, tripID)
        REQUIRE scenario.revision == baseRevision
        event = BudgetScenarioRevised(
          scenarioID,
          validateScenarioNameLimitsAndDisplayPatch(patch),
          previousRevision = baseRevision
        )
      reorderScenario(scenarioID, afterID?, beforeID?, baseRevision):
        scenario = budgetStore.requireForTrip(scenarioID, tripID)
        REQUIRE scenario.revision == baseRevision
        event = planValidatedBudgetScenarioMove(
          tripID,
          scenarioID,
          afterID,
          beforeID,
          baseRevision
        )
      removeScenario(scenarioID, baseRevision, expenseChoice):
        scenario = budgetStore.requireForTrip(scenarioID, tripID)
        REQUIRE scenario.revision == baseRevision
        REQUIRE expenseChoice is one of:
          detachExpensesAsUnbudgeted
          moveExpensesTo(otherScenarioID)
        IF expenseChoice is moveExpensesTo(otherScenarioID)
          REQUIRE otherScenarioID != scenarioID
          budgetStore.requireForTrip(otherScenarioID, tripID)
        event = BudgetScenarioRemoved(
          scenarioID,
          expenseChoice,
          preserveExpenses = true,
          recoverable = true
        )
    RETURN budgetProjection.applying(event), [event], cloudOutbox(event)
  }
END

FUNCTION budgetTotal(scenarioID) -> MoneySummary
  scenario = budgetStore.requireActive(scenarioID)
  expenses = expenseStore.forBudgetScenario(scenarioID)
  GROUP by ISO currency
  FOR expense
    amount =
      oneTime -> expense.minorUnits
      perDay -> expense.minorUnits * inclusiveDayCount(
        expense.applicableLocalDateRange
      )
      perPerson -> expense.minorUnits * expense.personCount
  RETURN limitsAndProjectedActualTotalsByCurrency plus unknownExpenseCounts;
    NEVER sum different currencies without a quoted rate
END

FUNCTION budgetStatus(scenarioID) -> [BudgetCurrencyStatus]
  scenario = budgetStore.requireActive(scenarioID)
  summary = budgetTotal(scenarioID)
  FOR currency IN union(summary.currencies, scenario.limitCurrencies)
    limit = scenario.limit(currency)
    knownBasis = max(
      summary.actualKnown(currency),
      summary.projectedKnown(currency)
    )
    unknownCount = summary.unknownExpenseCount(currency)
    state =
      IF limit is absent THEN noLimit
      ELSE IF limit == 0 AND knownBasis > 0 THEN exceeded
      ELSE IF limit == 0 AND unknownCount > 0 THEN indeterminate
      ELSE IF limit == 0 THEN within
      ELSE IF knownBasis > limit THEN exceeded
      ELSE IF ratioBasisPoints(knownBasis, limit)
        >= scenario.warningThresholdBasisPoints THEN nearLimit
      ELSE IF unknownCount > 0 THEN indeterminate
      ELSE within
    RETURN currency, state, knownBasis, limit,
      ratioIfDefined, scenario.warningThresholdBasisPoints, unknownCount,
      accessibleSummary = localizedNonColorStatusText(all disclosed values)
  NEVER report within when omitted/invalid expenses could cross the limit
END

FUNCTION compareBudgetScenarios(scenarioIDs, conversionContext?)
  scenarios = budgetStore.requireAllActiveSameTrip(scenarioIDs)
  summaries = scenarios.map { budgetTotal + budgetStatus }
  IF conversionContext is absent
    RETURN comparison retaining separate ISO-currency columns
  REQUIRE conversionContext contains user-confirmed dated rates, provider
    provenance, base currency, and rounding policy
  RETURN comparison with original totals plus explicitly converted projection
END
```

## Logbook and Stats

### `PS-LOG-001` — Append or correct a history occurrence

```text
FUNCTION appendLogEvent(input, envelope)
  RETURN executeCommand(envelope) {
    REQUIRE exactly one primary subject is present:
      input.itemID OR input.plannerEntryID OR input.episodeID
    subject = logSubjectStore.requireActive(input.primarySubject)
    REQUIRE subject.accountNamespace == envelope.accountNamespace
    IF input.sessionID exists
      session = sessionStore.require(input.sessionID)
      REQUIRE session.accountNamespace == envelope.accountNamespace
      REQUIRE input.itemID exists AND session.itemID == input.itemID
    IF input.checkpointID exists
      checkpoint = checkpointStore.require(input.checkpointID)
      REQUIRE checkpoint belongs to input.itemID and optional session config
    VALIDATE input.kind is supported by the primary subject kind
    VALIDATE occurredAt/date semantics and bounded progressSnapshot
    event = LogEvent(
      eventID = deterministicEventID(envelope.operationID),
      primarySubject = closedLogSubjectReference(input.primarySubject),
      occurrenceKind = input.kind,
      occurredAt = input.occurredAt,
      dateSemantics = input.dateSemantics,
      recordedAt = envelope.recordedAt,
      sourceEntity = input.source,
      sessionID = input.sessionID,
      checkpointID = input.checkpointID,
      progressSnapshot = input.progressSnapshot,
      durationSnapshot = input.durationSnapshot
    )
    RETURN event, [event], cloudAndAdapterOutbox(event)
  }
END

FUNCTION correctLogEvent(eventID, correction, envelope)
  RETURN executeCommand(envelope) {
    original = logStore.requireActive(eventID)
    REQUIRE original.accountNamespace == envelope.accountNamespace
    REQUIRE original.revision == correction.baseRevision
    REQUIRE correction.reason is nonempty
    REQUIRE correction.fields contains only:
      occurredAt, dateSemantics, progressSnapshot, durationSnapshot,
      occurrenceKind within original subject's supported kinds
    REQUIRE correction.fields cannot change primary subject, session,
      checkpoint, source provenance, recordedAt, or event identity
    validatedFields = logCorrectionValidator.validate(original, correction.fields)
    corrected = LogEventCorrected(
      originalEventID = eventID,
      correctedOccurredAt = correction.occurredAt,
      correctedFields = validatedFields,
      reason = correction.reason,
      correctsRevision = correction.baseRevision
    )
    RETURN correctedProjection, [corrected], cloudAndAdapterOutbox(corrected)
  }
END

FUNCTION removeLogOccurrence(eventID, reason, baseRevision, envelope)
  RETURN executeCommand(envelope) {
    original = logStore.requireActive(eventID)
    REQUIRE original.accountNamespace == envelope.accountNamespace
    REQUIRE original.revision == baseRevision
    REQUIRE reason is nonempty
    removed = LogEventRemoved(
      originalEventID = original.eventID,
      reason,
      occurredAt = envelope.occurredAt
    )
    RETURN correctedProjection,
      [removed],
      cloudAndAdapterOutbox(removed)
  }
END

FUNCTION restoreLogOccurrence(
  eventID,
  removalEventID,
  expectedRemovalGeneration,
  expectedRemovalRevision,
  reason,
  envelope
)
  RETURN executeCommand(envelope) {
    original = logStore.requireCanonicalOccurrence(eventID)
    REQUIRE original.accountNamespace == envelope.accountNamespace
    removal = logStore.requireCurrentEffectiveRemoval(eventID)
    REQUIRE removal.eventID == removalEventID
    REQUIRE removal.generation == expectedRemovalGeneration
    REQUIRE removal.revision == expectedRemovalRevision
    REQUIRE no later removal/restore/correction supersedes that exact revision
    REQUIRE reason is nonempty
    REQUIRE original primary subject resolves as either:
      active canonical subject
      | explicit TombstonedSubjectSnapshot bound to original.eventID and the
          subject's compact-purge generation
    restored = LogEventRestored(
      originalEventID = eventID,
      invertsRemovalEventID = removalEventID,
      invertsRemovalGeneration = expectedRemovalGeneration,
      reason,
      occurredAt = envelope.occurredAt
    )
    RETURN restored original occurrence projection with the same eventID,
      [restored],
      cloudAndAdapterOutbox(restored)
  }
END
```

This command does not delete the `LibraryItem`, other sessions, or other
occurrences. Restore is an inverse of one exact removal generation, not a new
LogEvent occurrence, and retry cannot create another history row. An annotation
is created through `PS-NOTE-001` targeting the
returned LogEvent; `LogEvent` has no second embedded note field.

### `PS-STATS-001` — Build deterministic statistics

```text
FUNCTION rebuildStats(range, locale, timeZone, calendarID) -> StatsProjection
  events = logStore.activeEffectiveEvents(range)
  canonical = applyCorrectionsAndTombstones(events)
  ratingEvents = ratingEventStore.activeEffectiveEvents(range)
  canonicalRatings = applyRatingCorrectionsAndClears(ratingEvents)
  plannerOccurrences = plannerLogProjection.activeOccurrences(range)
  metadata = metadataProjection.snapshotForSubjects(
    canonical.primarySubjectIDs,
    fields = [genre, decade, creator],
    retainUnknown = true
  )

  RETURN {
    totals: groupCount(canonical, category and occurrenceKind),
    timeline: bucketByLocalDate(canonical, timeZone, calendarID),
    duration: sumOnlyKnownDurationSnapshots(canonical),
    habits: computeDayAndTimePatterns(canonical, timeZone, calendarID),
    streaks: computeCalendarStreaks(canonical, timeZone, calendarID),
    topEntities: rankWithStableTieBreak(canonical),
    ratings: summarizeNormalizedRatingsWithRawScaleDisclosure(canonicalRatings),
    yearOverYear: compareAlignedCalendarRanges(
      canonical,
      range,
      timeZone,
      calendarID,
      disclosePartialCurrentPeriod = true
    ),
    milestonesAndFacts: evaluateVersionedDeterministicMilestoneRules(
      canonical,
      plannerOccurrences,
      ruleVersion = statsRuleVersion,
      omitUnsupportedClaims = true
    ),
    contentPatterns: summarizeGenreDecadeCreator(
      canonical,
      metadata,
      discloseKnownAndUnknownDenominators = true
    ),
    planner: {
      taskAndEventSummary: summarizePlannerKindsAndLifecycle(plannerOccurrences),
      locationSummary: summarizeOnlyExplicitAuthoredLocations(
        plannerOccurrences,
        noGeocodingInference = true
      ),
      visitMap: buildPrivateVisitMapFromExplicitCoordinatesOnly(
        plannerOccurrences,
        discloseMissingLocationCount = true
      )
    },
    dataQuality: countUnknownDatesDurationsMetadataAndLocations(
      canonical,
      metadata,
      plannerOccurrences
    ),
    presentation: localeAwareStatsPresentationMetadata(
      locale,
      timeZone,
      calendarID
    )
  }
END
```

Stats never invent duration for missing data and always disclose excluded or
unknown records.

### `PS-LIST-PACKAGE-001` — Send or import an independent list copy

```text
FUNCTION prepareListPackage(listID, packageVersion, envelope)
  list = listStore.requireActive(listID)
  REQUIRE packageVersion in supportedWritableListPackageVersions
  snapshot = projectionSnapshot.atOneRepositoryGeneration {
    list metadata, kind, stable entry order,
    provider identifiers, and safe manual item metadata
  }
  REQUIRE snapshot excludes [
    privateNotes, ratings, history, progress, personContexts,
    contactLinks, attachments, credentials, sync receipts
  ]
  artifact = atomicallyWriteAuthenticatedPackage(snapshot, packageVersion)
  RETURN artifact plus counts, checksum, schema version, and omission report
END

FUNCTION importListPackage(file, decisions, envelope)
  staged = boundedReader.validateSchemaChecksumCountsAndLimits(file)
  REQUIRE staged.version in supportedReadableListPackageVersions
  matches = duplicateMatcher.classifyByProviderIDAndSafeMetadata(staged.items)
  REQUIRE explicit decisions for every probable or ambiguous duplicate
  RETURN executeCommand(envelope) {
    create an independent recipient-owned list and required new LibraryItems
    reuse exact accepted existing LibraryItems
    preserve package order and safe manual metadata
    record source package digest for idempotency, not synchronization
    ASSERT no sender update channel, shared identity, or private excluded field
    RETURN import receipt, events, and private-cloud outbox for local results
  }
END
```

The prepared file may be handed to the system share sheet from the main app.
Receiving through Files/Open In or the import picker requires no Share Extension
or App Group. An inbound Share Extension remains a separately approved future
system integration.

## Import and migration

### `PS-IMPORT-001` — Select, preserve, and parse an artifact

```text
PREPUBLICATION_IMPORT_STATES = [
  preservedRaw, parsing, staged, matching, review, readyToCommit,
  committing, paused, needsCredentialRepair, failed
]

FUNCTION requireImportPrepublicationFence(
  sessionID,
  expectedAccountNamespace,
  expectedStoreBindingID,
  expectedStoreGeneration,
  expectedCancellationGeneration
)
  session = importStore.require(sessionID)
  REQUIRE session.state in PREPUBLICATION_IMPORT_STATES
  REQUIRE session.accountNamespace == expectedAccountNamespace
  REQUIRE session.storeBindingID == expectedStoreBindingID
  REQUIRE session.storeGeneration == expectedStoreGeneration
  REQUIRE session.cancellationGeneration == expectedCancellationGeneration
  REQUIRE storeCoordinator.activeBinding() matches account/store fields
  RETURN session
END

FUNCTION beginImport(
  sourceType,
  suppliedFile,
  expectedRepairSessionID?,
  envelope
)
  preflight = reserveCommandPreflight(envelope)
  IF preflight is Failure RETURN preflight
  IF preflight is committed
    reconciliation = reconcileDeviceCredentialReceipt(preflight.result)
    RETURN Success(preflight.result.withDeviceReconciliation(reconciliation))
  envelope = preflight.reservedEnvelope
  attemptID = envelope.operationID
  deviceBindingReceiptID = deterministicDeviceReceiptID(
    attemptID,
    "import-credential"
  )
  stagedSafeFile = none
  temporarySecretRefs = []
  canonicalCommitted = false
  TRY
    adapter = importAdapterRegistry.require(sourceType)
    partition = importSandbox.validatePartitionAndCopyWithoutExtraction(
      suppliedFile,
      outerLimits = [
        size, entryCount, pathTraversal, symlinks, decompressionRatio,
        nestedArchivePolicy, allowedMIMETypes
      ],
      secretPolicy = adapter.credentialPartitionPolicy,
      temporaryKeychainOwner = attemptID,
      temporaryKeychainExpiry = clock.now + importCredentialClaimTTL
    )
    stagedSafeFile = partition.policySafeFile
    temporarySecretRefs = partition.temporarySecretRefs
    REQUIRE partition.redactionManifest contains no reusable secret
    safeDigest = hash(stagedSafeFile.bytes)
    originalSourceDigest = partition.sourceSafeOpaqueOriginalDigest
    REQUIRE originalSourceDigest cannot be used to test low-entropy secret guesses
    adapterVersion = adapter.version
    sourceSchemaVersion = adapter.detectSourceSchemaVersion(stagedSafeFile)
    deviceCredentialLedger.prepareTemporaryBinding(
      deviceBindingReceiptID,
      ownerAttemptID = attemptID,
      rawKeychainRefs = temporarySecretRefs,
      accountNamespace = envelope.accountNamespace,
      storeBindingID = envelope.storeBindingID,
      storeGeneration = envelope.storeGeneration,
      expiresAt = clock.now + importCredentialClaimTTL
    )
    operationLedger.renewPreflightLease(attemptID)

    result = executeCommand(envelope) {
      existing = importStore.findBy(
        envelope.accountNamespace,
        activeStore.generation,
        sourceType,
        safeDigest,
        adapterVersion,
        sourceSchemaVersion
      )
      IF existing committed
        REQUIRE expectedRepairSessionID is absent
        receipt = ImportBeginReceipt(
          existing.id,
          created = false,
          deviceBindingReceiptID = none,
          claimRequired = false
        )
        RETURN receipt as duplicate import, [], []
      IF existing resumable
        IF expectedRepairSessionID exists
          REQUIRE existing.id == expectedRepairSessionID
          REQUIRE existing.credentialBindingState == needsCredentialRepair
          REQUIRE temporarySecretRefs is not empty
          REQUIRE existing.artifact.sha256 == safeDigest
          REQUIRE existing.adapterVersion == adapterVersion
          REQUIRE existing.sourceSchemaVersion == sourceSchemaVersion
          repaired = ImportCredentialRepairAuthorized(
            sessionID = existing.id,
            previousState = needsCredentialRepair,
            nextState = deviceBindingRequired(deviceBindingReceiptID),
            safeArtifactDigest = safeDigest,
            adapterVersion,
            sourceSchemaVersion
          )
          receipt = ImportBeginReceipt(
            existing.id,
            created = false,
            repairedCredentialBinding = true,
            deviceBindingReceiptID,
            claimRequired = true,
            expectedCancellationGeneration = existing.cancellationGeneration
          )
          RETURN receipt as credential repair, [repaired], []
        ELSE
          receipt = ImportBeginReceipt(
            existing.id,
            created = false,
            deviceBindingReceiptID = none,
            claimRequired = false
          )
          RETURN receipt as resumable import, [], []

      REQUIRE expectedRepairSessionID is absent

      artifact = ImportArtifact(
        id = deterministicChildEntityID(envelope.operationID, "artifact"),
        sourceType,
        sha256 = safeDigest,
        originalSourceDigest,
        byteCount = stagedSafeFile.byteCount,
        parserVersion = adapter.parserVersion,
        originalFilename = sanitizeImportDisplayFilename(
          suppliedFile.originalFilename,
          stripPathAndCredentialLikeComponents = true
        ),
        redactionManifest = partition.redactionManifest,
        backupPolicy = partition.artifactBackupPolicy,
        importedAt = envelope.recordedAt
      )
      artifact.protectedBytesRef = artifactStore.claimStagedFile(stagedSafeFile)
      session = ImportSession(
        deterministicChildEntityID(envelope.operationID, "session"),
        artifact.id,
        accountNamespace = envelope.accountNamespace,
        storeBindingID = envelope.storeBindingID,
        storeGeneration = envelope.storeGeneration,
        credentialBindingState =
          IF temporarySecretRefs is empty
          THEN notRequired
          ELSE deviceBindingRequired(deviceBindingReceiptID),
        adapterVersion,
        sourceSchemaVersion,
        state = preservedRaw,
        stateRevision = 1,
        cancellationGeneration = 0
      )
      selected = ImportSelected(session.id, artifact.id, artifact.sha256)
      preserved = ImportRawPreserved(
        session.id,
        artifact.id,
        parserVersion = artifact.parserVersion,
        adapterVersion,
        sourceSchemaVersion
      )
      job = durableJob(
        key = hash("parse-import", session.id, artifact.parserVersion),
        payload = ParseImport(
          session.id,
          session.accountNamespace,
          session.storeBindingID,
          session.storeGeneration,
          expectedCancellationGeneration = session.cancellationGeneration
        )
      )
      receipt = ImportBeginReceipt(
        sessionID = session.id,
        created = true,
        deviceBindingReceiptID =
          IF temporarySecretRefs is empty THEN none ELSE deviceBindingReceiptID,
        claimRequired = temporarySecretRefs is not empty,
        expectedCancellationGeneration = session.cancellationGeneration
      )
      RETURN receipt, [selected, preserved], [job]
    }
    IF result is Success
      canonicalCommitted = true
    IF result is Success AND result.claimRequired
      REQUIRE result.deviceBindingReceiptID == deviceBindingReceiptID
      deviceCredentialLedger.claimTemporaryBinding(
        deviceBindingReceiptID,
        expectedAttemptID = attemptID,
        importSessionID = result.sessionID,
        onlyIfCanonicalSessionStillRequiresThisReceipt = true,
        expectedCancellationGeneration = result.expectedCancellationGeneration
      )
      RETURN Success(result.withClaimRequired(false))
    IF result is Success AND result.claimRequired == false
      deviceCredentialLedger.deleteAttemptIfOwned(attemptID)
      keychain.deleteTemporarySetIfOwnedByAttempt(
        temporarySecretRefs,
        attemptID
      )
    RETURN result
  CATCH error
    failure = classify(error)
    operationLedger.recordFailedAttemptIfLeaseOwner(
      envelope.preflightReservation,
      failure,
      inSeparateOperationalTransaction = true
    )
    RETURN Failure(failure)
  FINALLY
    DELETE stagedSafeFile if unclaimed
    IF canonicalCommitted == false
      deviceCredentialLedger.deleteAttemptIfOwned(attemptID)
      keychain.deleteTemporarySetIfOwnedByAttempt(
        temporarySecretRefs,
        attemptID
      )
END

FUNCTION repairImportCredentialBinding(sessionID, suppliedFile, envelope)
  session = importStore.require(sessionID)
  REQUIRE session.accountNamespace == envelope.accountNamespace
  REQUIRE session.storeBindingID == envelope.storeBindingID
  REQUIRE session.storeGeneration == envelope.storeGeneration
  REQUIRE session.credentialBindingState == needsCredentialRepair
  expectedCancellationGeneration = session.cancellationGeneration
  artifact = artifactStore.require(session.artifactID)
  // Re-run the complete bounded partitioner. The caller cannot attach an
  // arbitrary credential to a session by presenting only a token or filename.
  result = beginImport(
    sourceType = artifact.sourceType,
    suppliedFile,
    expectedRepairSessionID = sessionID,
    envelope
  )
  REQUIRE importStore.require(sessionID).cancellationGeneration
    == expectedCancellationGeneration OR result is Cancelled
  RETURN result
END

ON launch and periodically for import credential receipts
  FOR each active ImportSession requiring a device binding
    find the committed ImportBeginReceipt with the same opaque binding receipt ID
    IF an attempt-owned temporary Keychain set exists
      claim it to (ImportSession, affected ImportRows) and mark local receipt bound
    ELSE IF no usable claimed binding exists
      pause only credential-dependent rows as needsCredentialRepair; preserve the
        artifact, normalized rows, decisions, counts, and noncredential rows
  FOR each cancelled, rolled-back, terminally failed, expired, or unreferenced
    binding receipt, durably delete its device-local Keychain items and isolated
    credential staging without touching canonical import evidence

JOB parseImport(
  sessionID,
  expectedAccountNamespace,
  expectedStoreBindingID,
  expectedStoreGeneration,
  expectedCancellationGeneration
)
  ACQUIRE lease
  TRY
    session = requireImportPrepublicationFence(
      sessionID,
      expectedAccountNamespace,
      expectedStoreBindingID,
      expectedStoreGeneration,
      expectedCancellationGeneration
    )
    REQUIRE session.state in [preservedRaw, parsing]
    artifact = artifactStore.require(session.artifactID)
    adapter = importAdapterRegistry.requireExactVersion(
      artifact.sourceType,
      session.adapterVersion
    )
    REQUIRE adapter.parserVersion == artifact.parserVersion
    REQUIRE adapter.supportsSourceSchemaVersion(session.sourceSchemaVersion)
    IF session.state == preservedRaw TRANSITION preservedRaw -> parsing
    REQUIRE artifactStore.verifyDigestStreaming(
      artifact.protectedBytesRef,
      artifact.sha256
    )
    protectedBytes = artifactStore.openProtectedRead(artifact.protectedBytesRef)

    STREAM adapter.parse(
      protectedBytes,
      sourceSchemaVersion = session.sourceSchemaVersion,
      resumeCheckpoint = session.parserCheckpoint
    ); never load an unbounded archive into memory
    FOR each source row
      session = requireImportPrepublicationFence(
        sessionID, expected account/store fields, expectedCancellationGeneration
      )
      raw = preserveCanonicalRawRepresentation(row)
      sourceRowID = adapter.stableSourceRowIdentity(row)
        OR deterministicFallback(row.sourcePosition, row.occurrenceOrdinal)
      IF sourceRowID already appeared in this artifact
        deterministically disambiguate with occurrence ordinal
        record warning retaining the original claimed ID
      rawDigest = hash(raw)
      prior = importHistory.latestObservation(
        artifact.sourceType,
        sourceRowID
      )
      observationState =
        IF prior exists AND prior.rawDigest == rawDigest
        THEN unchangedObservation
        ELSE IF prior exists
        THEN changedSourceObservation
        ELSE newObservation
      TRANSACTION
        REQUIRE importStore.require(sessionID).cancellationGeneration
          == expectedCancellationGeneration
        REQUIRE importStore.require(sessionID).state == parsing
        UPSERT ImportRow(
          sessionID,
          sourceRowID,
          currentRawDigest = rawDigest,
          observationState
        )
        APPEND immutable ImportRowObservation if absent by
          (artifact.id, sourceRowID, rawDigest), containing raw
        SAVE parser checkpoint, exact counters, and warnings
      COMMIT
    VERIFY parsed row count plus rejected source rows equals exact source total
    TRANSACTION
      REQUIRE importStore.require(sessionID).cancellationGeneration
        == expectedCancellationGeneration
      TRANSITION parsing -> staged
      ENQUEUE durable job if absent:
        key = hash("match-import", sessionID, artifact.sha256, adapter.version)
        payload = MatchImport(
          sessionID,
          session.accountNamespace,
          session.storeBindingID,
          session.storeGeneration,
          expectedCancellationGeneration
        )
    COMMIT
  CATCH import cancellation fence changed
    STOP without another row/checkpoint; cancellation owns cleanup and terminal state
  CATCH retryable parse interruption
    IF cancellation generation still equals expected
      KEEP parsing state and durable checkpoint; reschedule safely
    ELSE STOP; cancellation owns terminal state/cleanup
  CATCH terminal parse error
    IF cancellation generation still equals expected
      TRANSITION parsing -> failed while preserving raw artifact, warnings,
        exact checkpoint, and a safe retry/export action
    ELSE STOP; cancellation owns terminal state/cleanup
  FINALLY
    CLOSE protected bytes if opened
    RELEASE lease
END
```

### `PS-IMPORT-002` — Match and review rows

```text
JOB matchImport(
  sessionID,
  expectedAccountNamespace,
  expectedStoreBindingID,
  expectedStoreGeneration,
  expectedCancellationGeneration
)
  ACQUIRE lease
  TRY
    session = requireImportPrepublicationFence(
      sessionID,
      expectedAccountNamespace,
      expectedStoreBindingID,
      expectedStoreGeneration,
      expectedCancellationGeneration
    )
    REQUIRE session.state in [staged, matching]
    artifact = artifactStore.require(session.artifactID)
    adapter = importAdapterRegistry.requireExactVersion(
      artifact.sourceType,
      session.adapterVersion
    )
    IF session.state == staged TRANSITION staged -> matching
    FOR row IN unprocessedRows after session.matchCheckpoint paged
      session = requireImportPrepublicationFence(
        sessionID, expected account/store fields, expectedCancellationGeneration
      )
      observation = importObservationStore.require(
        artifact.id,
        row.sourceRowID,
        row.currentRawDigest
      )
      normalized = adapter.normalize(
        observation.raw,
        session.sourceSchemaVersion
      )
      localCandidates = identityMatcher.localCandidates(normalized)
      providerCandidates = importCandidateStore.loadCompleteBoundedSet(
        session.id,
        row.sourceRowID,
        row.currentRawDigest,
        adapter.version
      )
      IF adapter allows optional provider enrichment AND network is available
        FOR page IN importProviderMatcher.fetchCandidatePages(
          normalized,
          resumeCursor = row.providerEnrichmentCheckpoint,
          maxPages/maxCandidates/timeout from versioned adapter policy
        )
          REQUIRE every candidate retains provider/namespace/entity-kind/region/
            fetched-at provenance and never replaces source evidence
          TRANSACTION
            REQUIRE importStore.require(sessionID).cancellationGeneration
              == expectedCancellationGeneration
            REQUIRE importStore.require(sessionID).state == matching
            APPEND deduplicated provider candidates for this row
            SAVE row.providerEnrichmentCheckpoint and bounded counters
          COMMIT
      // The cursor says what remains to fetch; it is never the candidate set.
      // A crash after any persisted page, including the final page immediately
      // before classification, must rank every previously persisted candidate.
      providerCandidates = importCandidateStore.loadCompleteBoundedSet(
        session.id,
        row.sourceRowID,
        row.currentRawDigest,
        adapter.version
      )
      REQUIRE providerCandidates satisfy the persisted page/candidate-count digest
      candidates = identityMatcher.rank(localCandidates + providerCandidates)
      classification =
        exact stable ID -> exactMatch
        one high confidence -> proposedMatch
        multiple plausible -> ambiguous
        no match but valid -> proposedCustomItem
        invalid required data -> invalid
        same sourceRowID and rawDigest already committed -> duplicate
        same sourceRowID with changed rawDigest -> changedSourceRowNeedsReview
      TRANSACTION
        REQUIRE importStore.require(sessionID).cancellationGeneration
          == expectedCancellationGeneration
        REQUIRE importStore.require(sessionID).state == matching
        STORE normalized row, candidates, scores, reasons, and classification
        SAVE durable match checkpoint and exact counters
      COMMIT
    VERIFY matched + invalid rows equals staged row count
    TRANSACTION
      REQUIRE importStore.require(sessionID).cancellationGeneration
        == expectedCancellationGeneration
      TRANSITION matching -> review
    COMMIT
  CATCH import cancellation fence changed
    STOP without another provider request/checkpoint; cancellation owns cleanup
  CATCH retryable match interruption
    IF cancellation generation still equals expected
      KEEP matching state, row/provider-enrichment cursor, provenance, and durable
        match checkpoint; honor provider retry hints and reschedule safely
    ELSE STOP; cancellation owns terminal state/cleanup
  CATCH terminal matching error
    IF cancellation generation still equals expected
      TRANSITION matching -> failed while preserving normalized rows,
        candidates, raw evidence, counts, and repair/export action
    ELSE STOP; cancellation owns terminal state/cleanup
  FINALLY
    RELEASE lease
END

FUNCTION recordImportDecision(rowID, decision, envelope)
  RETURN executeCommand(envelope) {
    session = importStore.requireStateForRow(rowID, review)
    REQUIRE session.accountNamespace == envelope.accountNamespace
    REQUIRE session.storeBindingID == envelope.storeBindingID
    REQUIRE session.storeGeneration == activeStore.generation
    allowed = create | merge(candidateID) | keepSeparate | custom | skip
    VALIDATE decision against row classification
    event = ImportDecisionRecorded(
      rowID,
      decision,
      reviewerSource = envelope.source,
      recordedAt = envelope.recordedAt
    )
    decisionState = importDecisionProjection.applying(event)
    readyEvent =
      IF decisionState.everyReviewableRowHasValidDecision(session.id)
      THEN ImportReadyToCommit(session.id, decisionState.digest)
      ELSE none
    events = compact([event, readyEvent])
    RETURN decision, events, []
  }
END


FUNCTION cancelImport(sessionID, expectedStateRevision, envelope)
  RETURN executeCommand(envelope) {
    session = importStore.require(sessionID)
    REQUIRE session.accountNamespace == envelope.accountNamespace
    REQUIRE session.storeBindingID == envelope.storeBindingID
    REQUIRE session.storeGeneration == activeStore.generation
    IF session.state == cancelled RETURN exact prior cancellation receipt, [], []
    IF session.state in [committed, rolledBack]
      RETURN ImportAlreadyPublishedUseRollback(session.id), [], []
    REQUIRE session.state in PREPUBLICATION_IMPORT_STATES
    REQUIRE session.stateRevision == expectedStateRevision
    nextCancellationGeneration = session.cancellationGeneration + 1
    event = ImportCancelled(
      sessionID,
      cancelledFromState = session.state,
      expectedStateRevision,
      previousCancellationGeneration = session.cancellationGeneration,
      cancellationGeneration = nextCancellationGeneration,
      preserveRawArtifactFor = configuredImportRecoveryWindow
    )
    cleanupJobs = [
      durableDeviceCredentialBindingDelete(
        session.credentialBindingReceiptID,
        onlyIfOwnedByImportSession = session.id,
        throughCancellationGeneration = nextCancellationGeneration
      ),
      durableImportIsolatedStagingDelete(
        session.id,
        onlyAfterEveryWorkerWithOlderCancellationGenerationIsFenced = true
      )
    ]
    RETURN cancelledImportSummary(
        session.id,
        cancelledFromState = session.state,
        cancellationGeneration = nextCancellationGeneration
      ),
      [event],
      cleanupJobs
  }
END

FUNCTION importPreview(sessionID)
  RETURN sourceCount,
         countsByClassification,
         proposedCreates,
         proposedUpdates,
         skips,
         unresolved,
         failures,
         sampleDiffs
END
```

### `PS-IMPORT-003` — Prepare, publish, and reconcile

```text
FUNCTION requestImportCommit(sessionID, envelope)
  RETURN executeCommand(envelope) {
    session = importStore.requireState(sessionID, readyToCommit)
    REQUIRE session.accountNamespace == envelope.accountNamespace
    REQUIRE session.storeBindingID == envelope.storeBindingID
    REQUIRE session.storeGeneration == activeStore.generation
    REQUIRE no unresolved row lacking an explicit decision
    expectedCancellationGeneration = session.cancellationGeneration
    event = ImportCommitRequested(
      sessionID,
      session.decisionDigest,
      expectedCancellationGeneration
    )
    job = durableJob(
      key = hash("prepare-import", sessionID, session.decisionDigest),
      payload = PrepareImportWriteSet(
        sessionID,
        session.accountNamespace,
        session.storeBindingID,
        session.storeGeneration,
        expectedCancellationGeneration,
        commitRequestEventReference = event
      )
    )
    RETURN committingSummary, [event], [job]
  }
END

JOB prepareImportWriteSet(
  sessionID,
  expectedAccountNamespace,
  expectedStoreBindingID,
  expectedStoreGeneration,
  expectedCancellationGeneration,
  commitRequestEventID
)
  ACQUIRE lease
  TRY
    session = requireImportPrepublicationFence(
      sessionID,
      expectedAccountNamespace,
      expectedStoreBindingID,
      expectedStoreGeneration,
      expectedCancellationGeneration
    )
    REQUIRE session.state in [committing, paused]
    IF session.state == paused TRANSITION paused -> committing
    FOR row IN session.rows after session.prepareCheckpoint
      in stable sourceRowID order, paged
      session = requireImportPrepublicationFence(
        sessionID, expected account/store fields, expectedCancellationGeneration
      )
      TRANSACTION
        REQUIRE importStore.require(sessionID).cancellationGeneration
          == expectedCancellationGeneration
        REQUIRE importStore.require(sessionID).state == committing
        operationKey = hash(
          session.artifactHash,
          row.sourceRowID,
          row.currentRawDigest,
          row.decisionDigest
        )
        IF stagedImportMutation.exists(operationKey)
          VERIFY existing staged mutation digest matches the same row decision
        ELSE
          plan = planRowMutationAgainstRevision(row.decision)
          STORE immutable staged plan, expected base revision, and row events
        SAVE durable page checkpoint and counters
      COMMIT
    preparedDigest = digest(completeStableWriteSetAndCounters)
    publishEnvelope = stableChildOperationEnvelope(
      parentEventID = commitRequestEventID,
      childKey = "publish:" + preparedDigest,
      accountNamespace = session.accountNamespace,
      storeBindingID = session.storeBindingID,
      storeGeneration = session.storeGeneration,
      commandDigest = digest(sessionID, preparedDigest, "publishPreparedImport")
    )
    TRANSACTION
      REQUIRE importStore.require(sessionID).cancellationGeneration
        == expectedCancellationGeneration
      REQUIRE importStore.require(sessionID).state == committing
      MARK write set prepared with preparedDigest and exact counters while
        state remains committing
      ENQUEUE durable job if absent:
        key = hash("publish-import", sessionID, preparedDigest)
        payload = PublishPreparedImport(
          sessionID,
          preparedDigest,
          publishEnvelope,
          expectedStoreBindingID,
          expectedStoreGeneration,
          expectedCancellationGeneration
        )
    COMMIT
  CATCH import cancellation fence changed
    STOP without another plan/checkpoint/handoff; cancellation owns cleanup
  CATCH execution budget exhausted OR recoverable interruption
    IF cancellation generation still equals expected
      TRANSITION committing -> paused with checkpoint and retry schedule
    ELSE STOP; cancellation owns terminal state/cleanup
  CATCH terminal preparation error
    IF cancellation generation still equals expected
      TRANSITION committing -> failed while preserving raw, decisions,
        prepared pages, counters, and repair/export evidence
    ELSE STOP; cancellation owns terminal state/cleanup
  FINALLY
    RELEASE lease
END

FUNCTION publishPreparedImport(
  sessionID,
  preparedDigest,
  envelope,
  expectedStoreBindingID,
  expectedStoreGeneration,
  expectedCancellationGeneration
)
  RETURN executeCommand(envelope) {
    session = importStore.requirePrepared(sessionID, preparedDigest)
    REQUIRE session.accountNamespace == envelope.accountNamespace
    REQUIRE session.storeBindingID == expectedStoreBindingID
    REQUIRE envelope.storeBindingID == expectedStoreBindingID
    REQUIRE session.storeGeneration == expectedStoreGeneration
    REQUIRE session.cancellationGeneration == expectedCancellationGeneration
    REQUIRE session.state == committing
    REQUIRE storeCoordinator.activeBinding() matches account namespace,
      expectedStoreBindingID, and expectedStoreGeneration
    writeSet = stagedImportMutation.forSession(sessionID, stableOrder)
    stale = writeSet.filter(target no longer matches expected base revision)
    IF stale is not empty
      invalidated = ImportPreparedWriteSetInvalidated(
        sessionID,
        preparedDigest,
        staleRowIDs = stale.rowIDs
      )
      reviewEvents = stale.map { mutation ->
        ImportRowReturnedToReview(mutation.rowID, reason = staleBaseRevision)
      }
      events = [invalidated] + reviewEvents
      RETURN importReviewRequiredSummary(stale.rowIDs), events, []

    FOR mutation IN writeSet
      beforeImage = captureBeforeImage(mutation.target)
      APPLY mutation
      RECORD ImportMutation(
        id = deterministicChildEntityID(
          envelope.operationID,
          "import-mutation:" + mutation.operationKey
        ),
        importSessionID = session.id,
        importRowID = mutation.rowID,
        targetReference = mutation.target,
        operationKey = mutation.operationKey,
        beforeImage,
        afterRevision,
        resultingEntityIDs = entityIDs
      )

    totals = reconcile(
      source = session.sourceRowCount,
      created,
      updated,
      unchanged,
      skipped,
      unresolved = 0,
      failed
    )
    REQUIRE source == created + updated + unchanged + skipped + failed

    committed = ImportCommitted(
      sessionID,
      session.artifactHash,
      totals,
      preparedDigest
    )
    events = writeSet.rowEvents + [committed]
    RETURN totals, events, cloudAndAdapterOutbox(events)
  }
END
```

Preparation is resumable and invisible to normal library projections.
Publication is one local atomic transaction; termination rolls it back and the
same prepared digest can be retried. A base-revision change returns the session
to review instead of applying a stale plan.

### `PS-IMPORT-004` — Roll back without deleting later edits

```text
FUNCTION rollbackImport(sessionID, envelope)
  RETURN executeCommand(envelope) {
    session = importStore.requireState(sessionID, committed)
    REQUIRE session.accountNamespace == envelope.accountNamespace
    REQUIRE session.storeBindingID == envelope.storeBindingID
    REQUIRE session.storeGeneration == activeStore.generation
    mutations = importMutationStore.forSessionReverseOrder(sessionID)
    outcomes = []
    compensationEvents = []

    FOR mutation IN mutations
      current = load mutation.target
      IF current.revision == mutation.afterRevision
        inverse = importRollbackPlanner.planOwnerCompensation(
          mutation,
          current,
          expectedCurrentRevision = mutation.afterRevision,
          semanticChildKey = "rollback:" + mutation.id,
          source = importRollback(sessionID),
          occurredAt = envelope.occurredAt,
          rules = [
            imported creation -> generation-fenced owner tombstone retaining
              import/mutation lineage,
            imported update -> owner-typed compensating event restoring only
              mutation.beforeImage fields,
            imported event/occurrence -> exact inverse/compensating event rather
              than physical deletion,
            placement/relationship -> owner-specific inverse membership event,
            never mutate an aggregate projection or before-image directly
          ]
        )
        REQUIRE inverse.events is nonempty
        REQUIRE every inverse event names mutation.id, sessionID, target owner,
          expected after revision, and one stable child key
        compensationEvents += inverse.events
        outcomes += reversedByEvents(
          mutation.id,
          inverse.events.ids,
          inverse.ownerTombstoneGeneration?
        )
      ELSE
        outcomes += preservedLaterUserEdit
        compensationEvents += ImportRollbackConflictRecorded(
          sessionID,
          importMutationID = mutation.id,
          target = mutation.target,
          importedAfterRevision = mutation.afterRevision,
          currentRevision = current.revision,
          reason = laterEditPreserved
        )

    rolledBack = ImportRolledBack(
      sessionID,
      outcomes,
      compensationEventDigest = digest(compensationEvents.stableOrder)
    )
    events = compensationEvents + [rolledBack]
    destinationIntents = cloudAndAdapterOutbox(
      events,
      destructiveProviderEffects = blockedUntilExistingConsentOrFreshPreview
    )
    REQUIRE every reversed owner event/tombstone has its policy-allowed private
      cloud intent and every supported provider inverse has an inspectable
      queued/blocked intent in this same transaction
    RETURN outcomes, events, destinationIntents
  }
END
```

`TV_TIME_ADAPTER/v1` is a versioned implementation of `PS-IMPORT-001` through
`PS-IMPORT-004`; it is not a one-off direct database writer.

```text
TV_TIME_ADAPTER/v1 accepts these declared source row kinds:
  show | movie | season | episode | customList | customListEntry |
  historyOccurrence | rating | status

FUNCTION tvTimeStableSourceRowIdentity(row, artifact)
  IF row has a documented source row/event ID
    RETURN hash(
      "tv-time/v1",
      artifact.sourceAccountOpaqueID OR "unscoped-export",
      row.kind,
      row.documentedSourceID
    )
  RETURN hash(
    "tv-time/v1-fallback",
    artifact.originalSourceDigest,
    row.kind,
    row.stableContainerPath,
    row.sourcePosition,
    row.occurrenceOrdinal
  )
END

FUNCTION normalizeTVTimeRow(row, sourceSchemaVersion)
  REQUIRE sourceSchemaVersion is explicitly supported by TV_TIME_ADAPTER/v1
  PRESERVE source kind, stable row identity, raw digest, raw status vocabulary,
    raw rating value/scale, raw timestamp text/offset, and source IDs

  MATCH row.kind
    show OR movie:
      produce ContentCandidate with typed work/release claims and provenance
    season:
      produce typed ContentRelation/checkpoint-container candidate; never merge
        it into show or episode identity merely because a number matches
    episode:
      produce checkpoint/episode candidate scoped by show + season/special
        identity + source episode ID; position is not identity
    customList:
      produce a proposed regular DowntimeList with stable source provenance
    customListEntry:
      produce a proposed ListEntry only after its item and list decisions resolve
    historyOccurrence:
      produce one distinct occurrence proposal keyed by the source event ID or
        deterministic fallback; repeated watches remain separate events
    rating:
      preserve raw value and raw scale; normalized value is a reversible display
        projection, not replacement source truth
    status:
      map only vocabulary declared in the adapter's versioned mapping table;
        preserve unknown values as unknownSourceStatus requiring review

  IF a timestamp includes a numeric offset or named zone
    parse it as an Instant plus original zone/offset provenance
  ELSE IF it is date-only
    preserve LocalDate
  ELSE IF it is local date-time without zone
    preserve FloatingLocalDateTime(unknownZone) and require review before any
      ordering or instant conversion that depends on a zone
  NEVER substitute the device zone, UTC, noon, or an air-date guess

  duplicate policy:
    same sourceRowID + same rawDigest -> unchanged duplicate no-op
    same sourceRowID + different rawDigest -> changed source row review
    different IDs with similar semantics -> possible duplicate review, not merge
    unknown schema/status/scale -> preserved and reviewable, never guessed
END

FUNCTION planTVTimePublication(normalizedRows, reviewedDecisions)
  REQUIRE exact counts reconcile for every source row kind
  ORDER identity owners before list placements and history/rating references
  EMIT ordinary DownTimed semantic events with source = import(tvTime/v1)
  EMIT one TrackingSession/CheckpointCompletion/LogEvent occurrence per accepted
    history occurrence, including each rewatch as a distinct stable child event
  RETAIN raw rating scale/status/timestamp provenance in ImportRow evidence
  RETURN a normal prepared write set and ImportMutation links; do not bypass
    base-revision checks, rollback rules, cloud policy, or event idempotency
END
```

Golden adapter fixtures are release-gating and versioned with the adapter:

| Fixture | Source observation | Normalized/review result | Expected publication |
|---|---|---|---|
| `TVT-GOLD-001` | Show with stable ID and title | Exact show candidate | 1 content decision; 0 history events |
| `TVT-GOLD-002` | Movie with edition/year evidence | Movie release candidate; no title-only merge | 1 item decision after identity review |
| `TVT-GOLD-003` | Season plus two episodes | One typed season relation and two episode identities | 3 identity rows; positions do not become IDs |
| `TVT-GOLD-004` | Two history rows for the same episode with distinct source event IDs | Two occurrence proposals | 2 completion occurrences and 2 stable child LogEvents |
| `TVT-GOLD-005` | Repeated history rows without source event IDs but distinct source positions | Deterministic ordinal fallbacks with warning | 2 distinct occurrences on retry; no duplicate third event |
| `TVT-GOLD-006` | Zoned timestamp, date-only value, and zone-less local date-time | Instant, LocalDate, and `unknownZone` respectively | First two publish; third blocks time-dependent commit pending review |
| `TVT-GOLD-007` | Rating `7/10` and an undocumented scale | First preserves `7/10`; second is unknown scale | 1 reviewed RatingEvent; 1 unresolved row |
| `TVT-GOLD-008` | Known active/backlog/DNF vocabulary plus one future unknown token | Versioned known mappings plus preserved unknown | Known rows follow reviewed mapping; unknown stays reviewable |
| `TVT-GOLD-009` | Custom list with duplicate item references | One list proposal and duplicate-aware placements | Exact accepted unique placements; duplicate evidence retained |
| `TVT-GOLD-010` | Same source row ID and digest reimported | Unchanged duplicate | 0 new semantic events |
| `TVT-GOLD-011` | Same source row ID with changed digest | Changed-source-row review | 0 writes until a new explicit decision |
| `TVT-GOLD-012` | Unsupported schema version or malformed required identity | Preserved invalid/unsupported evidence | 0 canonical writes; exact failure count and exportable repair report |

The fixture runner asserts source count = created + updated + unchanged +
skipped + failed, stable IDs across retry, raw provenance preservation, and no
timezone, status, duplicate, scale, or rewatch inference.

## Trakt adapter

### `PS-TRAKT-001` — Connect and preview initial merge

```text
FUNCTION beginTraktConnection(requestedScopes, envelope)
  existingIntents = externalAccountStore.syncedIntentsForProvider(trakt)
  IF exactly one existing intent is desiredConnected AND
      deviceCredentialLedger.hasUsableBinding(existingIntents.one.id) == false
    RETURN relinkExistingTraktIntentOnThisDevice(
      existingIntents.one.id,
      requestedScopes,
      envelope.withCanonicalCommandType("relinkExistingTraktIntent")
    )
  IF existingIntents.count > 1
    RETURN Failure(Conflict(
      inlinePreview(providerAccountSelection, digest(existingIntents.safeIDs),
        "choose the existing provider account to relink"),
      no OAuth or new account performed
    ))
  preflight = reserveCommandPreflight(envelope)
  IF preflight is Failure RETURN preflight
  IF preflight is committed
    reconciliation = reconcileDeviceCredentialReceipt(preflight.result)
    RETURN Success(preflight.result.withDeviceReconciliation(reconciliation))
  envelope = preflight.reservedEnvelope

  attemptID = envelope.operationID
  accountID = deterministicChildEntityID(attemptID, "trakt-account")
  previewID = deterministicChildEntityID(attemptID, "initial-preview")
  deviceBindingReceiptID = deterministicDeviceReceiptID(
    attemptID,
    "trakt-credential"
  )
  credentialRef = none
  stagingID = none
  canonicalCommitted = false

  TRY
    oauthAttempt = deviceCredentialLedger.resumeOrCreateOAuthAttempt(
      attemptID,
      deviceBindingReceiptID,
      provider = trakt,
      requestedScopes,
      accountNamespace = envelope.accountNamespace,
      storeBindingID = envelope.storeBindingID,
      storeGeneration = envelope.storeGeneration,
      expiresAt = clock.now + connectionAttemptTTL
    )
    auth = oauthAttempt.resumeAuthorizedResultOrRun(
      isolatedOAuthSession(
        PKCE = true,
        state = oauthAttempt.stableUnpredictableState,
        exactRedirectURI = configuredRedirect,
        requestedScopes
      )
    )
    VERIFY state, redirect, issuer, audience, nonce, and returned scope
    REQUIRE auth.grantedScopes contains only requested and supported scopes
    providerSubjectDigest = stableNonsecretProviderSubjectDigest(
      provider = trakt,
      verifiedIssuer = auth.issuer,
      verifiedSubject = auth.subject
    )
    credentialRef = keychain.storeOrReuseTemporary(
      auth.tokens,
      ownerAttemptID = attemptID,
      bindingReceiptID = deviceBindingReceiptID,
      expiresAt = oauthAttempt.expiresAt
    )
    deviceCredentialLedger.attachTemporaryKeychainRef(
      deviceBindingReceiptID,
      credentialRef
    )
    operationLedger.renewPreflightLease(attemptID)

    remoteStaging = trakt.pullInitialSnapshot(
      auth.tokens,
      boundedBy = providerInitialPullLimits,
      resumeKey = attemptID
    )
    stagingID = providerStaging.normalizeOrReplaceAttempt(
      id = previewID,
      raw = remoteStaging,
      ownerAttemptID = attemptID,
      accountNamespace = envelope.accountNamespace,
      storeBindingID = envelope.storeBindingID,
      storeGeneration = envelope.storeGeneration,
      expiresAt = oauthAttempt.expiresAt,
      noCanonicalWrites = true
    )
    normalized = providerStaging.require(stagingID)
    operationLedger.renewPreflightLease(attemptID)

    result = executeCommand(envelope) {
      REQUIRE providerStaging.digest(stagingID) == normalized.digest
      matchingIntent = externalAccountStore.findByProviderSubjectDigest(
        trakt,
        providerSubjectDigest
      )
      IF matchingIntent exists
        RETURN RelinkExistingAccountRequired(matchingIntent.id), [], []
      account = ExternalAccount(
        id = accountID,
        provider = trakt,
        providerSubjectDigest,
        desiredConnection = connected,
        state = awaitingInitialConfirmation,
        scopes = auth.grantedScopes,
        credentialRequirement = perDeviceCredentialBinding
      )
      preview = buildInitialMergePreview(
        id = previewID,
        account.id,
        localProjection,
        normalized,
        accountNamespace = envelope.accountNamespace,
        storeBindingID = envelope.storeBindingID,
        storeGeneration = envelope.storeGeneration,
        issuedAt = clock.now,
        expiresAt = issuedAt + connectionAttemptTTL,
        buckets = [localOnly, remoteOnly, matched, ambiguous, conflicting]
      )
      preview = signOperationalPreview(preview)
      providerStaging.attachSignedPreview(stagingID, preview)
      proposed = TraktConnectionProposed(
        account.id,
        preview.id,
        preview.digest,
        grantedScopes = account.scopes,
        credentialState = deviceBindingRequired
      )
      receipt = TraktConnectionBeginReceipt(
        accountID = account.id,
        previewID = preview.id,
        deviceBindingReceiptID,
        claimRequired = true
      )
      RETURN receipt, [proposed], []
    }

    IF result is Failure RETURN result
    IF result is Success(RelinkExistingAccountRequired)
      RETURN result; FINALLY removes this unclaimed attempt so the next command
        relinks the exact existing intent without duplicate canonical state
    REQUIRE result.accountID == accountID
    REQUIRE result.previewID == previewID
    REQUIRE result.deviceBindingReceiptID == deviceBindingReceiptID
    canonicalCommitted = true
    deviceCredentialLedger.claimTemporaryBinding(
      deviceBindingReceiptID,
      expectedAttemptID = attemptID,
      accountID,
      credentialRef
    )
    providerStaging.claim(
      stagingID,
      expectedAttemptID = attemptID,
      previewID,
      provider = trakt,
      expectedAccountNamespace = envelope.accountNamespace,
      expectedStoreBindingID = envelope.storeBindingID,
      expectedStoreGeneration = envelope.storeGeneration,
      expectedNormalizedDigest = normalized.digest
    )
    RETURN Success(result.withClaimRequired(false))
  CATCH error
    failure = classify(error)
    operationLedger.recordFailedAttemptIfLeaseOwner(
      envelope.preflightReservation,
      failure,
      inSeparateOperationalTransaction = true
    )
    RETURN Failure(failure)
  FINALLY
    IF canonicalCommitted == false
      deviceCredentialLedger.deleteAttemptIfOwned(attemptID)
      keychain.deleteTemporaryIfOwnedByAttempt(credentialRef, attemptID)
      providerStaging.deleteIfOwnedByAttempt(stagingID, attemptID)
END

FUNCTION relinkExistingTraktIntentOnThisDevice(
  accountID,
  requestedScopes,
  envelope
)
  preflight = reserveCommandPreflight(envelope)
  IF preflight is Failure RETURN preflight
  IF preflight is committed
    RETURN reconcileDeviceCredentialReceipt(preflight.result)
  envelope = preflight.reservedEnvelope
  attemptID = envelope.operationID
  bindingReceiptID = deterministicDeviceReceiptID(attemptID, "trakt-relink")
  credentialRef = none
  TRY
    intent = externalAccountStore.requireDesiredConnected(accountID)
    REQUIRE intent.provider == trakt
    oauth = isolatedOAuthSession(
      PKCE = true,
      state = stableUnpredictableState(attemptID),
      exactRedirectURI = configuredRedirect,
      requestedScopes
    )
    VERIFY oauth state, redirect, issuer, audience, nonce, and granted scope
    subjectDigest = stableNonsecretProviderSubjectDigest(
      trakt,
      oauth.issuer,
      oauth.subject
    )
    REQUIRE constantTimeEqual(subjectDigest, intent.providerSubjectDigest)
      OR return wrongProviderAccountWithNoBindingChange
    REQUIRE oauth.grantedScopes contains intent.requiredScopes and contains only
      supported scopes
    credentialRef = keychain.storeTemporary(
      oauth.tokens,
      ownerAttemptID = attemptID,
      expiresAt = clock.now + connectionAttemptTTL
    )
    deviceCredentialLedger.prepareTemporaryBinding(
      bindingReceiptID,
      ownerAttemptID = attemptID,
      rawKeychainRefs = [credentialRef],
      ExternalAccount/account/store binding = exact,
      expectedCredentialCancellationGeneration =
        intent.credentialCancellationGeneration,
      expiresAt = clock.now + connectionAttemptTTL
    )
    result = executeCommand(envelope) {
      current = externalAccountStore.requireDesiredConnected(accountID)
      REQUIRE current.providerSubjectDigest == subjectDigest
      REQUIRE current.credentialCancellationGeneration
        == intent.credentialCancellationGeneration
      authorized = DeviceExternalAccountCredentialRelinkAuthorized(
        accountID,
        bindingReceiptID,
        expectedCredentialCancellationGeneration =
          current.credentialCancellationGeneration,
        grantedScopeDigest = digest(oauth.grantedScopes),
        scope = deviceOperational
      )
      wake = durableDeviceJob(
        key = hash(authorized.eventID, "elect-provider-sync"),
        payload = AcquireProviderSyncElectionAndRun(
          accountID,
          expected account/store fields,
          current.credentialCancellationGeneration
        )
      )
      RETURN TraktRelinkReceipt(accountID, bindingReceiptID), [authorized], [wake]
    }
    IF result is Success
      deviceCredentialLedger.claimTemporaryBinding(
        bindingReceiptID,
        expectedAttemptID = attemptID,
        accountID,
        expectedCredentialCancellationGeneration =
          intent.credentialCancellationGeneration,
        replaceOnlyThisDeviceBinding = true
      )
      RETURN Success(result.withClaimReconciled)
    RETURN result
  FINALLY
    keychain.deleteTemporaryIfOwnedByAttempt(credentialRef, attemptID)
    deviceCredentialLedger.deleteAttemptIfUnclaimedAndOwned(attemptID)
END

ON launch and periodically
  FOR each committed TraktConnectionBeginReceipt with claimRequired
    VERIFY receipt account/store binding still exists and account is previewing
    claim the exact attempt-owned Keychain item and staging into their
      device-local binding ledgers, then mark the local receipt reconciled
    IF either item is missing, mark connection needsRelinkOrRestartPreview;
      never treat the account as connected
  FOR each synced ExternalAccount with desiredConnection == connected and no
    usable binding on this device
    project `relink on this device`; preserve the canonical connection intent,
      cursors, shadows, mappings, and account ID, but do not run provider work or
      create a second ExternalAccount
  FOR each cancelled, failed, mismatched, or expired attempt
    delete only Keychain items and isolated staging owned by that attempt
  never serialize a Keychain reference into ExternalAccount, DomainEvent,
    operation result, CloudKit, log, portable export, or backup

FUNCTION confirmTraktConnection(previewID, decisions, envelope)
  RETURN executeCommand(envelope) {
    staged = providerStaging.requireClaimedFresh(
      provider = trakt,
      previewID,
      expectedAccountNamespace = envelope.accountNamespace,
      expectedStoreBindingID = envelope.storeBindingID,
      expectedStoreGeneration = envelope.storeGeneration
    )
    preview = staged.requireSignedPreviewWithExactNormalizedDigest()
    verifyOperationalPreview(preview, envelope)
    account = externalAccountStore.requireState(
      preview.accountID,
      awaitingInitialConfirmation
    )
    REQUIRE account.revision == decisions.expectedAccountRevision
    REQUIRE deviceCredentialLedger.hasUsableBinding(account.id)
    REQUIRE decisions resolve every ambiguous/conflicting row
    REQUIRE explicit pull mappings and any future push scope
    mutation = planConfirmedInitialMerge(preview, decisions)
    APPLY supported remote facts as source=trakt semantic events
    PROMOTE verified remote staging to ProviderShadow base
    ADVANCE initial cursor only after normalized facts and shadow are durable
    QUEUE only explicitly consented local pushes with stable operation IDs
    connected = TraktConnectionConfirmed(preview.accountID, preview.digest)
    events = mutation.events + [connected]
    stagingCleanup = durableStagingDelete(
      provider = trakt,
      previewID,
      ownerAttemptID = staged.ownerAttemptID,
      onlyIfExactTerminalProposalEvent = connected.eventID
    )
    RETURN connectionSummary, events, mutation.outbox + [stagingCleanup]
  }
END

FUNCTION cancelTraktConnection(previewID, envelope)
  RETURN executeCommand(envelope) {
    staged = providerStaging.requireClaimed(
      provider = trakt,
      previewID,
      expectedAccountNamespace = envelope.accountNamespace,
      expectedStoreBindingID = envelope.storeBindingID,
      expectedStoreGeneration = envelope.storeGeneration
    )
    preview = staged.requireSignedPreviewWithExactNormalizedDigest()
    REQUIRE preview.accountNamespace == envelope.accountNamespace
    REQUIRE preview.storeBindingID == envelope.storeBindingID
    REQUIRE preview.storeGeneration == envelope.storeGeneration
    account = externalAccountStore.requireState(
      preview.accountID,
      awaitingInitialConfirmation
    )
    REQUIRE account.revision == envelope.baseRevision
    cancelled = TraktConnectionCancelled(preview.accountID)
    credentialCleanup = durableDeviceCredentialBindingDelete(
      preview.accountID,
      ownerAttemptID = staged.ownerAttemptID,
      onlyIfExactTerminalProposalEvent = cancelled.eventID
    )
    stagingCleanup = durableStagingDelete(
      provider = trakt,
      previewID,
      ownerAttemptID = staged.ownerAttemptID,
      onlyIfExactTerminalProposalEvent = cancelled.eventID,
      expectedStoreBindingID = envelope.storeBindingID,
      expectedStoreGeneration = envelope.storeGeneration
    )
    RETURN cancelled, [cancelled], [credentialCleanup, stagingCleanup]
  }
END
```

Preview data is isolated staging, never `ProviderShadow`. No remote push occurs
before confirmation. Cancellation or failure removes temporary credentials and
staging while preserving all canonical local data.

### `PS-TRAKT-002` — Run an incremental two-way sync

```text
JOB runTraktSync(
  accountID,
  reason,
  expectedAccountNamespace,
  expectedStoreBindingID,
  expectedStoreGeneration,
  expectedCredentialCancellationGeneration
)
  ACQUIRE adapter lease keyed by accountID + expectedStoreBindingID
  election = providerSyncElection.acquireOrRenewWithCAS(
    accountID,
    expected account/store fields,
    expectedCredentialCancellationGeneration,
    candidateRegistration = deviceState.requireActiveRandomRegistrationTuple(),
    requireUsableDeviceCredentialBinding = true,
    leaseDuration = boundedProviderSyncLease,
    neverStoreCredentialOrDeviceName = true
  )
  IF election not acquired
    RELEASE adapter lease
    RETURN deferredToElectedDevice(election.safeLeaseExpiry)
  ACQUIRE store execution fence that prevents store replacement or account erase
    while a provider request and its receipt transaction are in flight
  TRY
    binding = storeCoordinator.activeBinding()
    REQUIRE binding.accountNamespace == expectedAccountNamespace
    REQUIRE binding.id == expectedStoreBindingID
    REQUIRE binding.generation == expectedStoreGeneration
    account = externalAccountStore.requireConnected(accountID)
    REQUIRE account.credentialCancellationGeneration
      == expectedCredentialCancellationGeneration
    REQUIRE providerSyncElection.isCurrentOwner(election)
    credential = deviceCredentialLedger.requireUsableBinding(
      accountID,
      expectedCredentialCancellationGeneration
    )
    base = providerShadow.lastCommittedSnapshot(accountID)
    cursor = syncCursor.lastCommitted(accountID)

    remoteDelta = trakt.pull(
      cursor,
      credential,
      stableRequestKey = hash(accountID, cursor, expectedStoreGeneration)
    )
    REQUIRE providerSyncElection.isCurrentOwner(election)
    BEGIN local transaction
      REQUIRE storeCoordinator.activeBinding() == binding
      REQUIRE externalAccountStore.requireConnected(accountID)
        .credentialCancellationGeneration
        == expectedCredentialCancellationGeneration
      REQUIRE providerSyncElection.isCurrentOwner(election)
      normalizedRemote = normalizeTrakt(remoteDelta)
      comparison = threeWayCompare(base, localProjection, normalizedRemote)

      APPLY remote-only supported changes as stable semantic source=trakt events
      STORE pull-side ProviderShadow values for normalized remote facts
      QUEUE local-only supported changes with stable operation IDs, desired
        digests, expected account/store binding, and credential generation
      CREATE conflicts for same-field incompatible changes
      ADVANCE pull cursor only after semantic events, projections, pull shadow,
        conflicts, and queued push intents are durable in this transaction
    COMMIT

    FOR queued operation in dependency order
      election = providerSyncElection.renewOrAdoptExact(election)
      REQUIRE providerSyncElection.isCurrentOwner(election)
      REQUIRE operation.accountNamespace == expectedAccountNamespace
      REQUIRE operation.storeBindingID == expectedStoreBindingID
      REQUIRE operation.storeGeneration == expectedStoreGeneration
      REQUIRE operation.credentialCancellationGeneration
        == expectedCredentialCancellationGeneration
      REQUIRE storeCoordinator.activeBinding() == binding
      REQUIRE externalAccountStore.requireConnected(accountID)
        .credentialCancellationGeneration
        == expectedCredentialCancellationGeneration

      IF operation has prior acceptance receipt OR operation.attempts > 0
        observed = trakt.fetchCurrentRemoteFact(operation.target, credential)
        REQUIRE storeCoordinator.activeBinding() == binding
        REQUIRE providerSyncElection.isCurrentOwner(election)
        IF observed matches operation.desiredDigest
          TRANSACTION
            REQUIRE storeCoordinator.activeBinding() == binding
            REQUIRE account is still connected at expected credential generation
            verify receipt, ACK outbox, and advance push-side ProviderShadow
          COMMIT
          CONTINUE

      response = trakt.push(
        operation,
        credential,
        stableSemanticOperationKey = operation.idempotencyKey
      )
      REQUIRE storeCoordinator.activeBinding() == binding
      REQUIRE providerSyncElection.isCurrentOwner(election)
      IF response accepted
        TRANSACTION
          REQUIRE account is still connected at expected credential generation
          PERSIST ProviderAcceptanceReceipt and mark verificationPending
        COMMIT
        observed = trakt.fetchCurrentRemoteFact(operation.target, credential)
        REQUIRE storeCoordinator.activeBinding() == binding
        REQUIRE providerSyncElection.isCurrentOwner(election)
        IF observed matches operation.desiredDigest
          TRANSACTION
            REQUIRE account is still connected at expected credential generation
            verify receipt, ACK outbox, and advance push-side ProviderShadow
          COMMIT
        ELSE
          keep verificationPending with bounded retry; DO NOT push blindly
      ELSE IF retryable
        schedule retry respecting retry-after; verify remote before next push
      ELSE
        create actionable terminal conflict/failure without advancing shadow
  CATCH provider election changed
    pause remaining work for the current elected device; do not issue another
      provider request, ACK, cursor/shadow advance, or retry checkpoint
  CATCH store binding, account state, or credential generation changed
    quarantine remaining work from the old binding; do not push, ACK, or advance
  FINALLY
    RELEASE store execution fence
    RELEASE provider election only if still exact owner; expiry permits takeover
    RELEASE adapter lease
END
```

Ratings are pushed only when the user changed the rating after the last base
shadow. Normalized round trips never create new changes. Pull cursors advance
with a durable pull merge; push shadows advance only after provider acceptance
is independently verified.

### `PS-TRAKT-003` — Handle deletes and disconnect

```text
ON remote deletion
  KEEP local item and history
  CREATE adapter conflict with choices:
    keepLocalDoNotRepush | restoreRemote | removeLinkOnly | mirrorToTrash
  NEVER hard-delete automatically

FUNCTION disconnectTrakt(accountID, envelope)
  RETURN executeCommand(envelope) {
    account = externalAccountStore.requireConnectedOrPreviewing(accountID)
    nextCredentialCancellationGeneration =
      account.credentialCancellationGeneration + 1
    cancelledOperations = adapterOutbox.planCancellationOrQuarantine(
      accountID,
      throughCredentialGeneration = account.credentialCancellationGeneration
    )
    disconnected = TraktDisconnected(
      accountID,
      preservedShadowGeneration = account.shadowGeneration,
      credentialCancellationGeneration = nextCredentialCancellationGeneration
    )
    cleanup = durableDeviceCredentialBindingDelete(
      accountID,
      throughCredentialGeneration = account.credentialCancellationGeneration
    )
    electionCleanup = durableProviderSyncElectionRelease(
      accountID,
      throughCredentialGeneration = account.credentialCancellationGeneration,
      onlyIfCurrentOwner = true
    )
    events = cancelledOperations.events + [disconnected]
    RETURN disconnectSummary,
      events,
      cloudOutbox(events.filter(isCanonicalConnectionState)) +
        [cleanup, electionCleanup]
  }
END
```

Canonical local data, provider shadows, and the audit journal remain. Optional
removal of noncanonical cached metadata is a separate previewed command. If
credential cleanup is interrupted, the account is already disconnected and no
adapter work can use the stale token; the durable cleanup retries.

## Private iCloud synchronization

### `PS-DEVICE-ACK-001` — Register devices and produce control acknowledgements

```text
ServerDeviceRegistrationRecord {
  randomDeviceRegistrationID: UUID
  registrationGeneration: Int
  state: pendingAdmission | active | retired
  accountControlNamespace: privacy-preserving stable account scope
  publicControlProof: policy-selected nonsecret verifier?  // absent pending admission
  registeredAtServerFence: ServerFence?
  retirementEffectiveFence: ServerFence?
  serverTimes: privacy-minimal
  // No device name, content/account identifier, network address, or secret.
  // No local state, opaque handle, verifier-plan revision, or private-key metadata
  // is serialized or uploaded. Server active requires verifier/fence and they are
  // immutable for that generation.
}

ProtectedLocalDeviceRegistrationOverlay {
  randomDeviceRegistrationID: UUID
  registrationGeneration: Int
  accountControlNamespace: privacy-preserving stable account scope
  state: pendingLocal | active | activeRegistrationKeyLost | retirementPending | retired
  publicControlProof: exact server verifier or locally prepared verifier?
  verifierPlanRevisionAndOpaqueKeyHandle: device-local protected reference?
  activationRotationRetirementOperationAndReceiptDigests: protected local lineage
  // pendingLocal may have no key/proof or one unaccepted verifier plan. Server stays
  // active while this overlay is retirementPending or activeRegistrationKeyLost
  // until authenticated retirement wins. Key-loss blocks signing and permits only
  // reviewed retirement/re-registration or typed recovery; same-generation
  // replacement is impossible. This entire overlay is excluded from network
  // payloads, CloudKit records, portable export, and ordinary backup.
}

ControlAcknowledgement {
  accountControlNamespace: OpaqueNamespace
  controlZoneID: OpaqueZoneID
  targetBindingScope: exact account/store/cloud/deletion generation scope
  registryPolicyVersion: Int
  deviceRegistrationID: UUID
  registrationGeneration: Int
  targetKind: purgeBarrier | eraseBarrier
  targetDigest: SHA256
  targetPublicationServerFence: ServerFence
  observedServerFence: ServerFence
  candidateDispositionDigest: SHA256
  deviceSignedEnvelopeDigest: SHA256
  authenticatedDeviceProof: proof over device-signed fields above only
  acknowledgedAtServerFence: ServerFence  // server receipt, added after upload
  authoritativeServerRecordRevision: OpaqueRevision
}

CONTRACT NeverCloudBoundRegistrationGenesisProof
  - Create once, in the protected device/store coordinator transaction that
    creates a genuinely new local-only store, only after proving no prior cloud
    binding, registration lineage, registration-operation receipt, or inherited/
    restored proof exists for the account/store generation.
  - Bind account namespace, store binding/generation, creation operation, and an
    immutable `never cloud-bound; no registration created` digest. It contains no
    content and is excluded from portable export/backup/restore.
  - Atomically consume/revoke it before the first cloud binding, pendingLocal
    registration creation, reviewed re-registration, restore target registration
    reservation, seed/rebind, or store-generation replacement. Those operations
    fail closed if consumption cannot commit with their own reservation.
  - Never recreate it from current absence. A consumed proof and any accepted or
    pending registration/cloud binding cannot coexist; startup repair treats that
    combination as corruption and queries authenticated server history.
END

FUNCTION createGenuinelyNewLocalOnlyStoreAndGenesisProof(
  creationOperationID,
  localAccountNamespace,
  predecessorProofConsumptionReceipt?
)
  // Sole concrete producer used by first launch and the narrowly eligible fresh-
  // store reset path. Restore/seed/rebind/general replace never call it.
  existing = deviceStoreCoordinator.fetchExactLocalStoreCreationReceipt(
    creationOperationID
  )
  IF existing exists
    REQUIRE it exactly and immutably binds operation/local account/new binding/
      generation/proof digest/predecessor consumption/history digests; same ID with
      different input is corruption
    REQUIRE active binding is that exact new store OR a protected later replacement
      receipt preserves it; RETURN existing without rerunning absence gates
  protectedHistory = deviceStoreCoordinator
    .requireCompleteInstallationCloudAndRegistrationLineage()
  REQUIRE protectedHistory has no cloud binding, pending/accepted registration,
    activation/rotation/retirement operation or receipt, consumed unexplained proof,
    restored/inherited authority, or orphan key reservation for this installation/
    account. On first launch, also require the one-time protected installation-
    bootstrap marker is unconsumed
  IF predecessorProofConsumptionReceipt exists
    REQUIRE it names the exact prior active never-cloud-bound proof and this same
      atomic store-replacement operation; a proof is not recreated from absence
  serverHistory =
    IF an authenticated cloud account/control namespace was ever associated
    THEN privateCloudControlPlane.fetchAuthenticatedInstallationRegistrationHistory(
      exact account namespace,
      deviceState.stableInstallationControlID
    )
    ELSE protectedHistory.proveNoAccountWasEverAssociated()
  REQUIRE serverHistory proves no active/retired/pending registration or cloud
    binding ever existed; unavailable/unknown blocks proof creation
  deviceStoreCoordinator.atomicCreateStoreBinding {
    REQUIRE no active canonical binding was concurrently installed
    CREATE empty local-only store with fresh random binding ID and monotonic generation
    CREATE exactly one protected NeverCloudBoundRegistrationGenesisProof bound to
      local account namespace, new binding/generation, creationOperationID,
      protected/server-history digest, and predecessor consumption when present
    CONSUME first-launch marker or predecessor proof in the same transaction
    PERSIST deterministic LocalStoreAndGenesisProofCreated receipt with exact
      operation/input/store/proof/history/predecessor digests in the protected ledger
    PUBLISH active binding only after both store and proof are durable
  }
  RETURN exact new binding plus proof receipt
END

FUNCTION ensureLocalRegistrationIdentityForCommand(
  localDeviceState,
  accountControlNamespace
)
  // This executes inside the same local repository transaction as the command.
  // It performs no Keychain or network work.
  registration = localDeviceState.registrationForAccount(accountControlNamespace)
  IF registration is absent
    registration = ATOMICALLY {
      CONSUME/REVOKE exact active NeverCloudBoundRegistrationGenesisProof if one
        exists; preserve its consumption receipt permanently in protected lineage
      persist pendingLocal(
        secureRandomUUID(),
        generation = 1,
        publicProof = none,
        opaqueKeyHandle = none,
        exact account control namespace; independent of replaceable store/cloud
          content generations
      )
    }
  IF registration.state in [retirementPending, retired, activeRegistrationKeyLost]
    RETURN RegistrationRecoveryRequired(
      exact old tuple plus activation/rotation/retirement or missing-key receipt,
      signingBlocked = true,
      local canonical command may still commit with a
        DeferredRegistrationRecoveryIntent bound to this exact tuple/effect, but no
        cloud/control delivery, re-signing, or new registration work is created
        until reviewed retirement/re-registration/recovery
    )
  REQUIRE registration state in [pendingLocal, active]
  RETURN registration
END

FUNCTION createReviewedRegistrationAfterRetirement(
  signedPreviewID,
  reviewedChoice,
  envelope
)
  preview = deviceRegistrationOperationLedger.requireFreshSignedPreview(
    signedPreviewID
  )
  REQUIRE preview binds exact account-control namespace, old ID/generation/
    verifier/retirement receipt, complete unresolved old-origin work set, current
    open account epoch/revision, and the resolved DEC-DEVICE-REGISTRY-001 choice
    of fresh random lineage ID or next monotonic lineage generation
  REQUIRE reviewedChoice explicitly dispositions every old local work item as
    alreadyAccepted, retryBeforeRetirement, preservedQuarantine, or cancelledBy
    authenticated barrier; no old entry is rebound or re-signed
  RETURN executeDeviceControlCommand(envelope) {
    REQUIRE authenticated account epoch still open and exact old retirement
      receipt remains current; `eraseBarrier`/`eraseVerified` fails closed and
      routes to device-global control bootstrap
    REQUIRE no active NeverCloudBoundRegistrationGenesisProof exists; if corrupt
      legacy state has one, atomically consume it with this reviewed reservation
    REQUIRE local old-work index exactly matches preview/dispositions
    ATOMICALLY persist one new `pendingLocal` tuple selected by resolved policy,
      with a fresh verifier/key reservation, old-retirement lineage proof, and
      explicit reviewed-work disposition receipt; never reuse the retired tuple,
      verifier, private key, server receipt, cloud token, or content generation
    QUEUE operation-keyed activation through
      `registerOrRefreshDeviceControlPlane`, whose account-epoch CAS decides
      against any concurrent barrier
    RETURN RegistrationRecoveryPending(new exact tuple)
  }
END

FUNCTION adoptAcceptedActivationForExactTuple(
  accountControlNamespace,
  exactRegistrationTupleAndVerifier
)
  // Device-global receipt adoption has no dependency on an active canonical/cloud
  // content binding. It is valid while a source store is frozen, reset, or remotely
  // unbound and can never create a new server activation.
  activationID = hash(
    "device-registration-activation-v1",
    accountControlNamespace,
    exactRegistrationTupleAndVerifier.id/generation/publicControlProof.digest
  )
  receipt = privateCloudControlPlane
    .fetchAcceptedRegistrationActivationReceiptForLogicalOperation(
      accountControlNamespace,
      activationID
    )
  IF receipt is absent RETURN notAccepted
  REQUIRE receipt authenticated and exactly binds activationID, namespace, tuple,
    verifier, accepted account-epoch revision, server fence, and immutable digest
  operation = deviceRegistrationOperationLedger.reserveOrLoadFromProtectedLineage(
    activationID,
    exactRegistrationTupleAndVerifier,
    accountControlNamespace
  )
  history = privateCloudControlPlane.fetchAuthenticatedExactRegistrationHistory(
    accountControlNamespace,
    exactRegistrationTupleAndVerifier.id/generation,
    expectedVerifierDigest = exactRegistrationTupleAndVerifier.publicControlProof.digest
  )
  matchingKey = deviceControlKeyStore.resolveExactNonexportableKeyFromProtectedLineage(
    exactRegistrationTupleAndVerifier.opaqueKeyHandle?,
    require public proof == receipt.acceptedPublicControlProof
  )
  protectedDeviceStateTransaction {
    ATTACH exact accepted activation receipt to operation once
    IF history says exact generation is active
      IF matchingKey exists
        adopt/promote exact tuple as active in account-scoped DeviceState
      ELSE
        adopt exact receipt/lineage as activeRegistrationKeyLost and install a
          signing-blocked recovery fence; never generate a same-generation key
    ELSE IF history has a later authenticated exact retirement
      reconcile exact activation then retirement receipts in fence order
    ELSE FAIL closed; absence or a different verifier is not adoption
  }
  IF history says active AND matchingKey is absent
    ENQUEUE reviewed retirement/re-registration or typed recovery path
    RETURN ActiveRegistrationKeyLost(receipt)
  RETURN adopted(receipt, history.currentDisposition)
END

FUNCTION registerOrRefreshDeviceControlPlane(
  localDeviceState,
  requiredRegistrationTuple?,
  requiredAccountControlNamespace?
)
  REQUIRE resolved DEC-DEVICE-REGISTRY-001 policy
  IF requiredRegistrationTuple has a public verifier AND
    requiredAccountControlNamespace exists
    adoption = adoptAcceptedActivationForExactTuple(
      requiredAccountControlNamespace,
      requiredRegistrationTuple
    )
    IF adoption != notAccepted RETURN adoption
  cloudBinding = cloudBindingStore.requireActiveForCurrentStore()
  accountControlNamespace = stableAccountControlNamespace(
    cloudBinding.accountNamespace
  )
  IF requiredAccountControlNamespace exists
    REQUIRE requiredAccountControlNamespace == accountControlNamespace
  registration =
    IF requiredRegistrationTuple exists
    THEN localDeviceState.requireExactPendingOrActive(
      requiredRegistrationTuple,
      accountControlNamespace
    )
    ELSE ensureLocalRegistrationIdentityForCommand(
      localDeviceState,
      accountControlNamespace
    )
  IF registration is RegistrationRecoveryRequired RETURN registration
  activationID =
    IF registration already has publicControlProof
    THEN hash(
      "device-registration-activation-v1",
      accountControlNamespace,
      registration.id/generation/publicControlProof.digest
    )
    ELSE none
  receipt =
    IF activationID exists
    THEN privateCloudControlPlane
      .fetchAcceptedRegistrationActivationReceiptForLogicalOperation(
        accountControlNamespace,
        activationID
      )
    ELSE none
  // An existing verifier-bearing tuple is receipt-first. A response-lost
  // activation must be adopted before this client inspects, creates, clears, or
  // replaces key material for that tuple.
  IF receipt exists
    activation = deviceRegistrationOperationLedger.reserveOrLoad(
      stable ID = activationID,
      exact registration tuple, verifier, account-control namespace, and policy
    )
    REQUIRE receipt is authenticated and exactly binds activation ID,
      registration ID/generation/verifier, namespace, accepted account-epoch
      revision, server fence, and immutable activation digest
    deviceRegistrationOperationLedger.attachReceipt(activation, receipt)
  ELSE
    IF registration has no opaqueKeyHandle/publicControlProof
      REQUIRE registration.state == pendingLocal; an active generation's verifier
        is immutable and missing key material enters explicit recovery/retirement,
        never same-generation replacement
      REQUIRE no verifier-bearing activation plan or accepted logical receipt exists
      keyReservation = deviceControlKeyStore.reserveOrLoad(
        registration.id,
        registration.generation,
        accountControlNamespace,
        keyPlanRevision = registration.nextUnacceptedKeyPlanRevision
      )
      key = keyReservation.generateOrAdoptNonexportableKey()
      localDeviceState.attachKeyHandleAndPublicProofCompareAndSet(
        registration exact tuple with no verifier,
        key.opaqueHandle,
        key.publicProof,
        keyPlanRevision
      )
      // Crash-before-attach is reconciled by the key reservation; an orphan key
      // is adopted for this exact tuple or deleted, never accumulated/rebound.
      registration = localDeviceState.requireExactPendingOrActive(
        registration tuple,
        accountControlNamespace
      )
      activationID = hash(
        "device-registration-activation-v1",
        accountControlNamespace,
        registration.id/generation/publicControlProof.digest
      )
    ELSE
      key = deviceControlKeyStore.resolveExactNonexportableKey(
        registration.opaqueKeyHandle,
        require public proof == registration.publicControlProof
      )
      IF key is unavailable
        REQUIRE a second authenticated logical-receipt query for activationID is
          absent and no deterministic child-attempt receipt is accepted
        ATOMICALLY abandon only this never-accepted verifier/key plan, preserve its
          immutable failure lineage, clear the pending tuple's verifier/handle by
          exact CAS, and increment keyPlanRevision; never alter ID/generation or an
          active tuple
        DELETE any resolvable orphan owned by the abandoned plan
        RETURN RegistrationActivationReplannedBeforeAcceptance; retry creates a new
          verifier under the next plan revision, never the missing verifier
    activation = deviceRegistrationOperationLedger.reserveOrLoad(
      stable ID = activationID,
      exact registration tuple, verifier, account-control namespace, policy, and
        keyPlanRevision
    )
    accountEpoch = privateCloudControlPlane
      .fetchAuthenticatedAccountControlEpoch(accountControlNamespace)
    IF accountEpoch does not permit registration for the current reviewed binding
      MARK activation blockedByControlEpoch with exact authenticated state;
      ENQUEUE device-global control bootstrap for the old binding;
      RETURN RegistrationAdmissionClosed without changing local pending tuple
    attempt = deviceRegistrationOperationLedger.reserveServerAttempt(
      activation,
      stable ID = hash(activation.id, accountEpoch.revision),
      expected account epoch/revision and immutable activation digest
    )
    signedActivation = canonicalRegistrationActivationEnvelope(
      attempt.id,
      accountControlNamespace,
      registration.id/generation/publicControlProof.digest,
      expectedAccountControlEpoch = accountEpoch,
      registryPolicyVersion
    )
    TRY
      receipt = privateCloudControlPlane.registerWithAccountEpochCAS(
        stableOperationKey = attempt.id,
        registration.id,
        registration.generation,
        registration.publicControlProof,
        proofOfPossession = deviceControlKeyStore.sign(
          registration.opaqueKeyHandle,
          digest(signedActivation)
        ),
        expectedAccountControlNamespace = accountControlNamespace,
        expectedAccountControlEpoch = accountEpoch,
        deterministic immutable activation receipt in the same atomic control
          zone,
        requireCurrentSystemAccountAuthentication = true,
        payloadAllowlist = randomIDGenerationStatePublicProofAndServerFencesOnly
      )
    CATCH responseLostOrAmbiguous
      receipt = privateCloudControlPlane
        .fetchRegistrationActivationReceiptByDeterministicID(
          accountControlNamespace,
          attempt.id
        )
    CATCH accountEpochCompareAndSetConflictBeforeAcceptance
      receipt = privateCloudControlPlane
        .fetchAcceptedRegistrationActivationReceiptForLogicalOperation(
          accountControlNamespace,
          activation.id
        )
      IF receipt is absent
        latest = privateCloudControlPlane.fetchAuthenticatedAccountControlEpoch(
          accountControlNamespace
        )
        deviceRegistrationOperationLedger.markAttemptRejected(attempt, latest)
        IF latest permits registration
          RETRY with a new child attempt keyed by latest.revision
        MARK activation blockedByControlEpoch and enqueue device-global control
          bootstrap; RETURN RegistrationAdmissionClosed
    REQUIRE receipt exists, is authenticated, and exactly matches activation;
      otherwise retry/conflict without issuing another logical activation
    deviceRegistrationOperationLedger.attachReceipt(activation, receipt)
  REQUIRE receipt has no user content, profile, device name, address, or secret
  REQUIRE activation and account-epoch CAS share the architecture-proven
    authenticated ordering boundary, so activation is either included before a
    target snapshot or rejected after its barrier—never an unseen active middle
  currentServerRegistration = privateCloudControlPlane
    .fetchAuthenticatedExactRegistrationHistory(
      accountControlNamespace,
      registration.id,
      registration.generation
    )
  matchingAcceptedKey = deviceControlKeyStore.resolveExactNonexportableKey(
    registration.opaqueKeyHandle,
    require public proof == receipt.acceptedPublicControlProof
  )
  TRANSACTION
    REQUIRE local tuple/verifier and activation reservation still match
    IF currentServerRegistration is active
      IF matchingAcceptedKey exists
        deviceState.promoteExactPendingRegistrationToActiveOnce(receipt)
      ELSE
        deviceState.adoptExactActivationReceiptAndMarkActiveRegistrationKeyLost(
          receipt,
          immutable missing-key/verifier/activation-operation evidence; never
            generate, attach, or substitute a same-generation key
        )
    ELSE IF currentServerRegistration has a later authenticated exact retirement
      deviceState.reconcileExactRetiredGenerationAndReceipt(
        currentServerRegistration
      )
    ELSE
      FAIL closed; never infer activation/retirement from absence
    MARK activation locallyReconciled
  COMMIT
  IF currentServerRegistration is active AND matchingAcceptedKey is absent
    ENQUEUE reviewed active-registration-key-loss recovery that can only retire the
      accepted generation with resolved recovery authority and create a reviewed
      new lineage/generation; block all signing and content/control delivery
    RETURN ActiveRegistrationKeyLost(
      exact accepted activation receipt and immutable recovery route
    )
  // Adoption is attempted before checking whether current admission is closed.
  // Thus a server activation accepted before an erase barrier but whose response
  // was lost can still become locally known and satisfy ACK/retirement handling.
  RETURN receipt
END

FUNCTION requiredAckSnapshot(
  accountControlNamespace,
  controlZoneID,
  targetBindingScope,
  targetKind,
  targetDigest,
  publicationServerFence,
  registryPolicyVersion
)
  snapshot = ackSnapshotStore.loadOrCreateCompareAndSet(
    accountControlNamespace,
    controlZoneID,
    targetBindingScope,
    targetKind,
    targetDigest,
    publicationServerFence
  ) {
    registrations = privateCloudControlPlane.activeRegistrationsAsOf(
      accountControlNamespace,
      controlZoneID,
      publicationServerFence
    )
    REQUIRE registrations came from an authenticated complete control query
    RETURN immutable AckSnapshot(
      accountControlNamespace,
      controlZoneID,
      targetBindingScope,
      targetKind,
      targetDigest,
      publicationServerFence,
      requiredRegistrationGenerations =
        registrations.stableIDGenerationAndPublicVerifierDigestSet,
      registryPolicyVersion = registryPolicyVersion
    )
  }
  REQUIRE snapshot has the exact same account-control namespace, proven zone,
    target account/store/cloud/deletion binding, target/fence, immutable
    ID/generation/verifier set, and registryPolicyVersion; retry/app upgrade or
    account switch never recaptures it under current policy/scope
  RETURN snapshot
END

FUNCTION exactAckSnapshotSatisfied(snapshot)
  FOR required IN snapshot.requiredRegistrationGenerations
    ack = find authenticated acknowledgement matching snapshot exact account
      namespace/control zone/target binding/policy, target kind/digest/fence, and
      required registration ID/generation/verifier
    retirement = find authenticated exact retirement receipt under snapshot's
      policy plus target-specific disposition from
      `retirementDispositionForTarget`
    IF ack exists AND (
      retirement is absent OR
      ack.acknowledgedAtServerFence < retirement.retirementEffectiveFence
    )
      REQUIRE ack.observed fence reaches snapshot publication fence, candidate
        disposition is valid, device proof verifies the complete scoped envelope,
        and acknowledged-at fence/revision is independently authenticated
      ACCEPT ACK disposition; a later valid retirement may coexist and does not
        make the target unsatisfiable
    ELSE IF retirement exists AND (
      ack is absent OR retirement.retirementEffectiveFence <
        ack.acknowledgedAtServerFence
    )
      REQUIRE retirement names that exact generation, is no earlier than target
        publication, has required device/person/policy proof, and its exact
        target-specific accepted-write disposition is valid
      ACCEPT retirement disposition
    ELSE
      FAIL closed: simultaneous/noncomparable or contradictory ACK/retirement
        evidence cannot establish which authorization was effective
    // A later registration generation, a different target ACK, inactivity
    // without a policy receipt, or absence from a later registry query is never
    // inferred as satisfaction.
  RETURN true only when every required generation has one valid disposition
END

FUNCTION retirementDispositionForTarget(snapshot, requiredGeneration, receipt)
  accepted = privateCloudControlPlane.authoritativeWritesFromOriginThroughFence(
    requiredGeneration exact ID/generation/verifier,
    receipt.retirementEffectiveFence,
    snapshot target scope
  )
  REQUIRE query is authenticated and complete under snapshot.registryPolicyVersion
  MATCH snapshot.targetKind
    purgeBarrier:
      IF any accepted target restore/newer mutation is not dominated by the
        exact purge control epoch, supersede/cancel purge and RETURN notSatisfied
    eraseBarrier:
      REQUIRE every accepted old-generation write is included in the
        authoritative post-barrier erase inventory or rejected by its epoch
  RETURN immutable target-specific retirement disposition bound to snapshot,
    required generation, accepted-write query fence/digest, and receipt
END

FUNCTION deliverControlAckIntent(intentID)
  intent = controlAckIntentStore.acquireLease(intentID)
  IF lease unavailable RETURN retryLater
  ackRecordKey = hash(
    "DownTimed.ControlAckRecord.v1",
    intent.accountControlNamespace/controlZoneID/targetBindingScope,
    intent.registryPolicyVersion,
    intent.deviceRegistrationID/deviceRegistrationGeneration,
    intent.targetKind/digest/publicationServerFence
  )
  TRY
  acceptedAck = privateCloudControlPlane.fetchAckReceiptByDeterministicRecordKey(
    intent.accountControlNamespace,
    intent.controlZoneID,
    ackRecordKey
  )
  IF acceptedAck exists
    REQUIRE authenticated receipt exactly binds every immutable intent/snapshot
      field, stored registration tuple/verifier digest, candidate-disposition/
      signed-envelope digests, and server acceptance fence/revision
    controlAckIntentStore.atomicAttachAcceptedReceiptAndCompleteTaskOnce(
      intent,
      acceptedAck
    )
    RETURN acceptedAck  // current registration/key may already be retired/deleted
  registrationHistory = privateCloudControlPlane
    .fetchAuthenticatedExactRegistrationHistory(
      intent.accountControlNamespace,
      intent.deviceRegistrationID,
      intent.deviceRegistrationGeneration,
      expectedVerifierDigest = intent.deviceRegistrationVerifierDigest
    )
  IF registrationHistory has an effective retirement after publication
    disposition = retirementDispositionForTarget(
      intent.immutableAckSnapshot,
      intent exact required registration generation/verifier,
      registrationHistory.retirementReceipt
    )
    controlAckIntentStore.markSatisfiedByExactRetirement(
      intent,
      disposition
    )
    RETURN disposition
  // Local key state is required only if the authenticated registry says this exact
  // generation is still active and an ACK signature is actually necessary.
  registration = deviceState.requireExactRegistration(
    intent.deviceRegistrationID,
    intent.deviceRegistrationGeneration,
    intent.accountControlNamespace
  ) OR storeOperationLedger.requirePreservedEraseControlRegistration(intent)
  REQUIRE intent exact account-control namespace, control zone, target binding
    scope, registry policy, target kind/digest/publication fence match its
    immutable AckSnapshot; a coincident digest/fence in another scope is invalid
  IF registration.state == pendingLocal AND registrationHistory has exact
    activation accepted before intent.targetPublicationServerFence
    adoption = adoptAcceptedActivationForExactTuple(
      intent.accountControlNamespace,
      registration exact tuple/verifier/opaque handle when preserved
    )  // adopts accepted activation before testing current admission state
    IF adoption is ActiveRegistrationKeyLost
      RETURN AckBlockedByActiveRegistrationKeyLoss(exact activation receipt)
    registration = deviceState.requireExactRegistration(
      registration.id/generation,
      intent.accountControlNamespace
    )
  REQUIRE registrationHistory proves registration active at target publication
    and currently active for signing; local state alone is insufficient
  exactAckKey = deviceControlKeyStore.resolveExactNonexportableKey(
    registration.opaqueKeyHandle,
    require public proof == registration.publicControlProof ==
      intent.deviceRegistrationVerifierDigest
  )
  IF exactAckKey is absent
    deviceState.markExactActiveRegistrationKeyLost(
      registration,
      immutable ACK intent/target/missing-key evidence; never substitute a key
    )
    controlAckIntentStore.markBlockedNeedsReviewedRegistrationRecovery(
      intent,
      exact activation/rotation and missing-key evidence
    )
    RETURN AckBlockedByActiveRegistrationKeyLoss
  REQUIRE intent.observedServerFence >= intent.targetPublicationServerFence
  MATCH intent.targetKind
    purgeBarrier:
      REQUIRE the canonical merge installed the exact dominating barrier and
        every older local target mutation is durably accepted, cancelled, or
        quarantined by that barrier
      REQUIRE an item-scoped purge control-epoch fence is installed; an offline
        restore cannot commit after ACK, and an online restore must first win an
        atomic server epoch supersession
    eraseBarrier:
      REQUIRE either a remote erase-barrier merge or the initiating
        StoreOperationReservation durably froze the exact source write boundary,
        captured its inventory, and quarantined every prior-generation outbox/
        pull/job; the observation may live in the protected coordinator because
        the frozen canonical source cannot merge its own erase barrier
  disposition = intent.targetSpecificCandidateDispositionReceipt
  signedEnvelope = canonicalControlAckEnvelope(
    domain = "DownTimed.ControlAck.v1",
    intent.accountControlNamespace/controlZoneID/targetBindingScope,
    intent.registryPolicyVersion,
    registration.id/generation,
    intent.targetKind/digest/publicationServerFence,
    observedServerFence = intent.observedServerFence,
    candidateDispositionDigest = disposition.digest
  )
  proof = deviceControlKeyStore.sign(
    exactAckKey.opaqueHandle,
    digest(signedEnvelope)
  )
  receipt = privateCloudControlPlane.upsertAckIdempotently(
    record key = ackRecordKey,
    intent.accountControlNamespace,
    intent.controlZoneID,
    intent.targetBindingScope,
    intent.registryPolicyVersion,
    registration.id,
    registration.generation,
    intent.targetKind,
    intent.targetDigest,
    observedServerFence = intent.observedServerFence,
    candidateDispositionDigest = disposition.digest,
    deviceSignedEnvelopeDigest = digest(signedEnvelope),
    authenticatedDeviceProof = proof
  )
  REQUIRE receipt names the exact namespace/zone/target binding/policy,
    registration generation, target digest/publication/observed fences,
    candidate-disposition digest, and signed-envelope digest
  REQUIRE receipt.acknowledgedAtServerFence and
    receipt.authoritativeServerRecordRevision are authenticated server-assigned
    acceptance metadata, not device-signed or copied from the request
  controlAckIntentStore.atomicAttachAcceptedReceiptAndCompleteTaskOnce(
    intent,
    receipt
  )
  RETURN receipt
  FINALLY
    controlAckIntentStore.releaseLeaseIfOwner(intentID, intent.fencingToken)
END

FUNCTION rotateDeviceRegistrationProof(
  rotationOperationID,
  accountControlNamespace,
  registrationID,
  expectedGeneration,
  expectedVerifierDigest,
  oldKeyOrExplicitRecoveryProof
)
  REQUIRE accountControlNamespace is the immutable authenticated namespace supplied
    by the operation reservation/caller, not derived from current DeviceState; an
    accepted response-lost rotation remains adoptable after local advancement
  operation = deviceRegistrationOperationLedger.reserveOrLoad(
    kind = proofRotation,
    stable ID = rotationOperationID,
    exact account namespace, ID, expected generation/verifier/policy, and next
      generation
  )
  receipt = privateCloudControlPlane.fetchAcceptedRotationReceiptForLogicalOperation(
    accountControlNamespace,
    operation.id
  )
  IF receipt exists
    REQUIRE receipt is authenticated and exactly binds this logical operation,
      account namespace, old ID/generation/verifier, next generation/verifier,
      policy, accepted account epoch/revision, and immutable rotation digest
    rotationOutcome = ownLogicalOperationReceipt(receipt)
  IF receipt is absent
    verifierPlan = deviceRegistrationOperationLedger
      .loadExactUnacceptedRotationVerifierPlan(operation)
    IF verifierPlan exists
      newKey = deviceControlKeyStore.resolveExactNonexportableKey(
        verifierPlan.opaqueKeyHandle,
        require public proof digest == verifierPlan.newPublicVerifierDigest
      )
      IF newKey is unavailable
        REQUIRE a second authenticated logical-receipt query and every deterministic
          child-attempt receipt query prove no accepted rotation for this verifier
        deviceRegistrationOperationLedger
          .abandonUnacceptedRotationVerifierPlanAndAttempts(
            operation,
            verifierPlan,
            immutable missing-key evidence and next monotonic verifier-plan revision
          )
        DELETE any resolvable orphan owned by the abandoned plan
        verifierPlan = none
    IF verifierPlan is absent
      verifierPlan = deviceRegistrationOperationLedger
        .reserveNextRotationVerifierPlanIfAbsent(
          operation,
          next verifier-plan revision and expectedGeneration + 1
        )
      newKey = deviceControlKeyStore
        .prepareOrAdoptNonexportableNextGeneration(verifierPlan)
      deviceRegistrationOperationLedger.attachExactVerifierAndOpaqueHandleByCAS(
        verifierPlan,
        newKey.publicProof,
        newKey.opaqueHandle
      )
    REQUIRE newKey exactly matches operation's current unaccepted verifier plan
    TRANSACTION
      REQUIRE exact local ID/generation/verifier is active and no different
        rotation/retirement fence owns it
      unresolved = localOperationIndex.allUnresolvedOutboxAckAndControlWork(
        exact origin ID/generation/verifier
      )
      IF unresolved is not empty
        RETURN RotationBlockedUntilExactOriginWorkDrainedOrReviewed(
          immutable counts/IDs; no server or local generation change
        )
      INSTALL durable local rotationPending fence owned by operation; new
        commands cannot bind to the old generation after this point
    COMMIT
    current = privateCloudControlPlane.requireAuthenticatedExactActiveRegistration(
      accountControlNamespace,
      registrationID,
      expectedGeneration,
      expectedVerifierDigest
    )
    accountEpoch = privateCloudControlPlane.fetchAuthenticatedAccountControlEpoch(
      accountControlNamespace
    )
    IF accountEpoch does not permit rotation
      deviceRegistrationOperationLedger.markBlockedByControlEpoch(
        operation,
        accountEpoch,
        retain operation-owned local fence and transfer reconciliation to the
          device-global erase/bootstrap task
      )
      ENQUEUE device-global control bootstrap
      RETURN RotationBlockedByControlEpoch
    attempt = deviceRegistrationOperationLedger.reserveServerAttempt(
      operation,
      stable ID = hash(operation.id, current.revision, accountEpoch.revision),
      exact current registry/account-epoch revisions and rotation digest
    )
    signedRotation = canonicalRegistrationRotationEnvelope(
      attempt.id,
      current exact tuple/revision,
      accountEpoch,
      new generation/public verifier digest,
      registryPolicyVersion
    )
    oldAuthorityProof = produceOrValidateOldRegistrationOrResolvedRecoveryProof(
      oldKeyOrExplicitRecoveryProof,
      domain = "DownTimed.RegistrationRotationOldAuthority.v1",
      digest(signedRotation),
      exact old tuple/account epoch/attempt
    )
    newKeyPossessionEnvelope = canonicalRegistrationRotationNewKeyEnvelope(
      domain = "DownTimed.RegistrationRotationNewKeyPossession.v1",
      operation.id,
      attempt.id,
      accountControlNamespace,
      old exact ID/generation/verifier,
      new generation/newKey.publicProof.digest,
      accountEpoch exact revision,
      digest(signedRotation)
    )
    newKeyPossessionProof = deviceControlKeyStore.sign(
      newKey.opaqueHandle,
      digest(newKeyPossessionEnvelope)
    )
    REQUIRE newKeyPossessionProof verifies against the exact planned new verifier
    TRY
      receipt = privateCloudControlPlane
        .compareAndSetRotationWithAccountEpochCAS(
          stableOperationKey = attempt.id,
          current exact registry revision/state/verifier and account epoch,
          newGeneration = expectedGeneration + 1,
          newPublicVerifier = newKey.publicProof,
          signedRotationDigest and oldAuthorityProof,
          newKeyPossessionEnvelope/proof,
          deterministic immutable rotation receipt in the same ordering zone
        )
    CATCH responseLostOrAmbiguous
      receipt = privateCloudControlPlane.fetchRotationReceiptByDeterministicID(
        accountControlNamespace,
        attempt.id
      )
    CATCH registryOrAccountEpochCompareAndSetConflictBeforeAcceptance
      receipt = privateCloudControlPlane
        .fetchAcceptedRotationReceiptForLogicalOperation(
          accountControlNamespace,
          operation.id
        )
      IF receipt is absent
        latestEpoch = privateCloudControlPlane
          .fetchAuthenticatedAccountControlEpoch(accountControlNamespace)
        latestRegistration = privateCloudControlPlane
          .fetchAuthenticatedExactRegistrationHistory(
            accountControlNamespace,
            registrationID,
            expectedGeneration
          )
        deviceRegistrationOperationLedger.markAttemptRejected(
          attempt,
          latestEpoch/latestRegistration
        )
        IF latestEpoch permits rotation AND latestRegistration is exact active
          RETRY with a new fenced child attempt; local rotation fence remains
            owned by the logical operation
        MARK operation blockedByControlEpochOrRegistryAdvance; transfer the local
          fence to explicit reconciliation/remote-erase handling and never leave
          it ownerless; RETURN inspectable blocked outcome
  REQUIRE receipt authenticated/exact and proves old generation retired plus new
    generation active at one account-epoch-ordered fence; same ID with different
    digest fails closed. It also proves both exact old/recovery authority and new-
    key possession were verified for the accepted attempt
  acceptedNewKey = deviceControlKeyStore.resolveExactNonexportableKey(
    operation verifier-plan handle matching receipt.newPublicVerifierDigest
  )
  TRANSACTION
    ADOPT exact receipt even if current server state later advanced
    IF acceptedNewKey exists
      deviceState.activateNewGenerationAndRetainOldDispositionReceiptExactlyOnce(
        receipt,
        acceptedNewKey.opaqueHandle
      )
      RELEASE operation-owned rotation fence onto the new active generation
    ELSE
      deviceState.adoptRotationReceiptAndMarkNewGenerationKeyLostExactlyOnce(
        receipt,
        retain old-generation disposition and an immutable signing-blocked fence;
          never generate a key for the accepted new verifier
      )
    MARK operation locallyReconciled
  COMMIT
  IF acceptedNewKey is absent
    ENQUEUE reviewed active-registration-key-loss recovery that can only retire the
      accepted generation under resolved recovery authority and create a reviewed
      later generation/lineage
    RETURN ActiveRegistrationKeyLost(exact accepted rotation receipt)
  // Pending old-generation work is never rebound. Lost-old-key recovery with
  // unresolved work remains an explicit reviewed blocked state; it cannot
  // silently discard/re-sign that work to make rotation succeed.
  RETURN receipt
END

FUNCTION retireDeviceRegistration(
  retirementOperationID,
  accountControlNamespace,
  registrationID,
  expectedGeneration,
  expectedState,
  expectedVerifierDigest,
  registryPolicyVersion,
  confirmationOrPolicyEvidence,
  exactOriginWorkDispositionReceipt?,
  transitionAuthority = deviceOrPolicyDefault
)
  REQUIRE explicit person confirmation OR the resolved, disclosed server-time
    inactivity/appeal policy at registryPolicyVersion is satisfied
  operation = deviceRegistrationOperationLedger.reserveOrLoad(
    kind = retirement,
    stable ID = retirementOperationID,
    exact namespace/ID/generation/state/verifier/policy/evidence digest
  )
  receipt = privateCloudControlPlane
    .fetchAcceptedRetirementReceiptForLogicalOperation(
    accountControlNamespace,
    operation.id
  )
  retirementOutcome =
    IF receipt exists THEN ownLogicalOperationReceipt(receipt) ELSE absent
  IF receipt is absent
    serverHistory = privateCloudControlPlane.fetchAuthenticatedExactRegistrationHistory(
      accountControlNamespace,
      registrationID,
      expectedGeneration,
      expectedVerifierDigest
    )
    IF serverHistory has exact effective retirement with policy-valid proof
      existingReceipt = serverHistory.retirementReceipt
      existingDisposition = buildTargetAcceptedWriteDispositionForExistingRetirement(
        exact tuple/verifier/policy/fence,
        existingReceipt,
        exactOriginWorkDispositionReceipt?
      )
      retirementOutcome = satisfiedByExistingExactRetirement(
        existingReceipt,
        existingDisposition
      )
    ELSE
      current = serverHistory.requireExactActiveRegistration(
        accountControlNamespace,
        registrationID,
        expectedGeneration,
        expectedVerifierDigest
      )
      IF this installation owns the retiring generation
        TRANSACTION
          REQUIRE exact local tuple is in expectedState and operation owns or adopts
            its retirement fence
          unresolved = localOperationIndex.allUnresolvedOutboxAckAndControlWork(
            exact origin ID/generation/verifier
          )
          REQUIRE unresolved is empty OR exactOriginWorkDispositionReceipt
            authentically preserves/cancels/quarantines every listed operation
          INSTALL durable retirementPending fence; no new local work may bind old
            generation
        COMMIT
      accountEpoch = privateCloudControlPlane.fetchAuthenticatedAccountControlEpoch(
        accountControlNamespace
      )
      attempt = deviceRegistrationOperationLedger.reserveServerAttempt(
        operation,
        stable ID = hash(operation.id, current.revision, accountEpoch.revision),
        exact current registry/account-epoch revisions and retirement digest
      )
      TRY
        receipt = privateCloudControlPlane.advanceToRetiredGenerationWithCAS(
          stableOperationKey = attempt.id,
          current exact registry revision/state/verifier and account epoch,
          registryPolicyVersion,
          confirmationOrPolicyEvidence,
          exactOriginWorkDispositionReceipt?,
          authenticated proof required by DEC-DEVICE-REGISTRY-001 OR exact typed
            resolved person/system recovery authority,
          transitionAuthority,
          deterministic immutable retirement receipt in the same ordering zone
        )
      CATCH responseLostOrAmbiguous
        receipt = privateCloudControlPlane.fetchRetirementReceiptByDeterministicID(
          accountControlNamespace,
          attempt.id
        )
      CATCH registryOrAccountEpochCompareAndSetConflictBeforeAcceptance
        receipt = privateCloudControlPlane
          .fetchAcceptedRetirementReceiptForLogicalOperation(
            accountControlNamespace,
            operation.id
          )
        IF receipt is absent
          latestEpoch/registration = authenticated complete current control state
          deviceRegistrationOperationLedger.markAttemptRejected(
            attempt,
            latestEpoch/registration
          )
          IF latest registration is already exact retired with policy-valid proof
            existingReceipt = its authenticated retirement receipt
            existingDisposition = buildTargetAcceptedWriteDispositionForExistingRetirement(
              exact tuple/verifier/policy/fence,
              existingReceipt,
              exactOriginWorkDispositionReceipt?
            )
            retirementOutcome = satisfiedByExistingExactRetirement(
              existingReceipt,
              existingDisposition
            )
          ELSE IF latest registration is exact active AND latest account epoch
            permits this retirement disposition, including under an erase barrier
            RETRY with a new fenced child attempt
          ELSE
            MARK operation inspectable blockedByControlEpochOrRegistryAdvance;
            transfer any local retirement fence to explicit reconciliation and
            RETURN without claiming retirement
  IF retirementOutcome is absent
    retirementOutcome = ownLogicalOperationReceipt(receipt)
  MATCH retirementOutcome
    ownLogicalOperationReceipt:
      REQUIRE receipt is authenticated and exactly matches operation; adoption is
        allowed even when current registry later advanced because its acceptance
        fence proves this exact retirement
    satisfiedByExistingExactRetirement:
      REQUIRE existing receipt is authenticated and exactly matches namespace/ID/
        generation/verifier/policy, is effective, and its target-specific accepted-
        write disposition covers the frozen old-work scope
      deviceRegistrationOperationLedger.markSupersededAndReconciled(
        operation,
        existing receipt/disposition; never claim this operation was accepted
      )
      receipt = existingReceipt
  MATCH retirementOutcome
    ownLogicalOperationReceipt:
      deviceState.reconcileExactRetirementReceiptOnceWhenLocallyOwned(
        receipt,
        operation,
        require receipt.logicalOperationID == operation.id
      )
    satisfiedByExistingExactRetirement:
      deviceState.reconcileExistingExactRetirementReceiptWithoutClaimingOperation(
        receipt,
        existingDisposition,
        supersededLocalOperation = operation,
        require receipt.logicalOperationID != operation.id OR explicitly prove the
          typed existing-retirement branch; never attach it as this operation's
          accepted receipt
      )
  REQUIRE retirement is inspectable before/after its declared effective fence
  REQUIRE all later content/control writes carrying an older registration
    generation are rejected or isolated from current projections
  RETURN receipt
END

ON every private-cloud content write
  INCLUDE origin random device registration ID/generation and cloud write
    generation plus authenticated proof over operation/payload digest; never
    include a device name
  REJECT/QUARANTINE a record whose origin registration was retired at the
    record's server fence or whose generation is unknown/older

ON a pull transaction that observes purge/erase control targets
  atomically persist one target/device-generation `ControlAckIntent` plus its
  observed fence and target-specific candidate-disposition dependencies in the
  same transaction as the canonical/control merge and committed change token;
  deliver it after commit. Attempted fetch/staging is not acknowledgement, and
  crash after token commit cannot lose the intent.

ON a pull transaction that observes an ordinary session terminal barrier
  merge the aggregate epoch/candidate evidence and token atomically, but create
  no device ACK intent or registration snapshot. A stale local candidate is an
  inspectable aggregate conflict; it cannot delay the accepted completion.
```

The device registry/control ACK zone is not a canonical content store or an
adapter. It is excluded from ordinary backup/export/restore and survives only
according to the resolved deletion-barrier policy. Public verification material
is nonsecret; its private proof key remains nonexportable in Keychain and never
enters CloudKit content, logs, backup, or export.

`ControlEpochRecord` is the server-admission state for an account generation or
one aggregate/tombstone target. It contains only target scope/stable opaque key,
monotonic epoch, state (`open` with optional live/recovery content generation,
`terminalBarrier`, `purgeBarrier`,
`compactionLocked`, `eraseBarrier`, `eraseVerified`,
`eraseCancelledToLocalOnly`), target digest, registry
policy version where applicable, authenticated publication fence, and the last
accepted stable operation-key/transition digest. A privacy-minimal
`ControlTransitionReceiptRecord` in the same proven atomic zone contains the
deterministic receipt ID, hashed operation key, target scope, expected/next epoch
digests, signed transition and mutation digests, origin registration-tuple
digest, accepted server fence/revision, and retention state—never content,
device name, profile, private proof, or reusable credential.

```text
CONTRACT control epochs
  - Every syncable event/outbox intent captures the local mirror's exact required
    account/aggregate/tombstone epochs. Unknown is an explicit value, never zero.
  - A local command may commit while an epoch is unknown, but delivery is blocked
    until an authenticated complete query either binds a one-time resolution
    receipt proving the initial/open epoch and matching base, or produces a
    conflict/barrier disposition. It never guesses/rebases silently.
  - Publishing/superseding a terminal, purge, compaction, or erase barrier and
    advancing its epoch is one atomic same-zone server transition. A content save
    succeeds only under CAS against every captured epoch in that same transition.
    The selected DEC-SYNC-001 `CKSyncEngine` topology must prove this atomic
    server transition; otherwise the affected protocol and release promise are
    unavailable.
  - Pull commits the server epoch into the exact local mirror with facts,
    projections, token, and a ControlAckIntent/BackgroundTask only for a declared
    destructive purge/erase target. Crash cannot expose a new barrier with an
    old writable local epoch; terminal-session epochs never create fleet ACK work.
  - Restore imports no source epoch/token. A new cloud generation begins
    `unknown` and must hydrate/review before delivery. Account change quarantines
    old mirrors and attempts; it never rebinds them.
  - Portable export/backup omit the control epoch records and reconstruct no
    device/control authority on restore.
  - The server transition atomically writes the next `ControlEpochRecord`, every
    declared content/barrier mutation, and the deterministic transition receipt.
    Receipt ID is a domain-separated hash of account-control namespace, zone,
    and stable operation key. The same ID with a different immutable digest is
    corruption and fails closed; it is never overwritten or treated as retry.
  - A receipt remains queryable until its operation owner is terminally
    reconciled on every required device/control path plus the disclosed maximum
    offline/recovery horizon. GC itself is a fenced control transition and keeps
    the last accepted operation key/digest on the epoch record. If retention
    cannot prove safe response-loss adoption, destructive finalization blocks.

FUNCTION performControlEpochTransition(spec, ownerOperationID, linkedOutboxID?)
  NORMALIZE a singleton `expectedEpoch`/`nextEpoch` into one exact epoch set;
    multi-scope content writes provide `expectedEpochs`/`nextEpochs`
  reservation = controlTransitionLedger.reserveOrLoad(
    stable ID =
      IF linkedOutboxID exists
      THEN hash(
        "DownTimed.OutboxTransition.v1",
        spec account namespace/control zone/target store binding ID/generation/
          cloud write generation/linkedOutboxID
      )
      ELSE hash(
        "control-transition-v1",
        ownerOperationID,
        spec account/zone/target,
        spec expected/next epoch set,
        spec mutation digest
      ),
    exact account/store/cloud binding and command digest
  )
  IF reservation has no authenticatedServerReceipt
    accepted = privateCloudControlPlane.fetchTransitionReceiptByDeterministicID(
      accountControlNamespace = spec.accountControlNamespace,
      zoneID = spec.controlZoneID,
      stableOperationKey = reservation.id
    )
    IF accepted exists
      REQUIRE accepted authenticated immutable binding/spec/owner/expected-next
        epoch/signed-transition/mutation digests exactly match reservation
      controlTransitionLedger.attachAuthenticatedServerReceipt(
        reservation,
        accepted
      )
    ELSE
      IF spec.transitionAuthority is coordinatorLeaseContinuationAuthority
        REQUIRE linkedOutboxID is absent and target kind is erase lease renewal,
          batch checkpoint, completion, or cancel only
        leaseView = privateCloudControlPlane.requireAuthenticatedExactCoordinatorLease(
          spec account/zone/barrier/deletion generation/owner nonce/fencing
            token/control revision
        )
        REQUIRE leaseView chains to an accepted initial/takeover authority receipt
          and is unexpired/current at acceptance
        authorityEnvelope = canonicalCoordinatorLeaseTransitionEnvelope(
          leaseView exact scope/owner/token/revision,
          spec expected/next epochs and complete mutation digest,
          ownerOperationID
        )
        authorityProof = storeOperationLedger.authorizeWithCoordinatorLease(
          leaseView,
          authorityEnvelope
        )
      ELSE IF spec.transitionAuthority is typedResolvedPersonSystemRecovery
        REQUIRE linkedOutboxID is absent and spec.target kind is only erase
          takeover/renewal/completion/cancel
        REQUIRE DEC-DEVICE-REGISTRY-001 explicitly resolved this authority,
          current system iCloud authentication matches the account, and the
          server recovery-authority revision/challenge/proof are exact and
          nonreplayable in this control zone
        authorityView = privateCloudControlPlane
          .refreshAuthenticatedRecoveryAuthority(spec exact account/zone)
        authorityEnvelope = canonicalRecoveryControlTransitionEnvelope(
          domain = "DownTimed.RecoveryControlTransition.v1",
          authorityView safe type/revision/challenge digest,
          spec exact expected/next epochs and complete mutation digest,
          ownerOperationID
        )
        authorityProof = resolvedRecoveryAuthorityProvider.signOrAuthorize(
          authorityEnvelope,
          require explicit person/system confirmation
        )
      ELSE
        origin =
          IF linkedOutboxID exists
          THEN require its exact account-scoped origin registration/key
          ELSE deviceState.requireActiveRegistrationForAccount(
            spec.accountControlNamespace
          ) OR storeOperationLedger.requirePreservedEraseControlRegistration(spec)
        originRegistryView = privateCloudControlPlane
          .refreshAuthenticatedRegistration(
            spec.accountControlNamespace,
            spec.controlZoneID,
            origin.id,
            origin.generation
          )
        REQUIRE originRegistryView says exact generation/verifier is active and
          not past an effective retirement fence
      IF spec.transitionAuthority is neither typedResolvedPersonSystemRecovery
        nor coordinatorLeaseContinuationAuthority
        signedTransition = canonicalControlTransitionEnvelope(
          domain = "DownTimed.ControlTransition.v1",
          origin registration ID/generation/verifier digest,
          spec account-control namespace/zone/target,
          spec expected/next epoch set,
          spec complete control/content mutation digest,
          ownerOperationID,
          linkedOutboxID?
        )
        originProof = deviceControlKeyStore.sign(
          origin.opaqueKeyHandle,
          digest(signedTransition)
        )
      IF spec.mutations installs a new erase coordinator owner/public verifier
        authorizingAuthorityDigest =
          IF spec.transitionAuthority is typedResolvedPersonSystemRecovery
          THEN digest(authorityView exact revision/challenge, authorityEnvelope,
            authorityProof)
          ELSE digest(originRegistryView exact revision/state/verifier/fence,
            signedTransition, originProof)
        REQUIRE coordinator-lease continuation authority never installs a new owner;
          takeover uses device or typed recovery authority
        leaseEstablishmentEnvelope = canonicalCoordinatorLeaseEstablishmentEnvelope(
          domain = "DownTimed.CoordinatorLeaseEstablishment.v1",
          reservation.id,
          spec exact account/zone/barrier/deletion generation/new owner nonce/
            fencing token/control revision/public verifier/mutation digest,
          authorizingAuthorityDigest
        )
        leaseEstablishmentProof =
          storeOperationLedger.signWithExactReservedNonexportableLeaseKey(
            spec.newCoordinatorLeaseKeyHandle,
            digest(leaseEstablishmentEnvelope)
          )
        REQUIRE proof verifies against the exact new public verifier. This code
          runs only after deterministic receipt lookup proved absence; if the key
          is unavailable, fail `leaseEstablishmentKeyUnavailableBeforeAcceptance`
          and publish no barrier/owner
      TRY
        receipt = privateCloud.atomicConditionalModify(
          stableOperationKey = reservation.id,
          expected control record revisions/epochs = spec.expectedEpochs,
          next control epochs/records = spec.nextEpochs plus last accepted
            operation key/transition digest,
          content/barrier mutations = spec.mutations,
          deterministic immutable transition receipt record in the same zone,
          authorization =
            IF coordinator lease authority
            THEN exact lease owner/token/revision plus authority envelope/proof
            ELSE IF typed recovery authority
            THEN exact recovery-authority revision plus authority envelope/proof
            ELSE origin registration tuple plus expected registry revision/state/
              retirement fence and signed transition digest/origin proof,
          additionalCoordinatorLeaseEstablishmentAuthorization =
            IF installing new coordinator
            THEN exact establishment envelope/proof/public verifier
            ELSE none,
          isAtomicSameZone = true
        )
      CATCH responseLostOrAmbiguous
        receipt = privateCloudControlPlane
          .fetchTransitionReceiptByDeterministicID(
            spec.accountControlNamespace,
            spec.controlZoneID,
            reservation.id
          )
      REQUIRE receipt exists, is authenticated, exactly matches the reserved
        transition, and proves the origin tuple, typed recovery authority, or
        scoped coordinator lease authority was valid at the acceptance fence;
        when it installed a new coordinator verifier it also proves the exact
        lease-establishment signature verified in that atomic acceptance
        under the same server ordering boundary; a
        different/missing result is conflict or retry, never a second logical
        mutation
      controlTransitionLedger.attachAuthenticatedServerReceipt(
        reservation,
        receipt
      )
  // Receipt adoption precedes current-origin validation. A generation may have
  // rotated/retired after legitimate server acceptance; the authenticated
  // receipt proves its validity at the acceptance fence and still permits local
  // reconciliation without possessing the old key.
  TRANSACTION
    REQUIRE exact local binding or quarantine receipt for a replaced store
    REQUIRE every local mirror equals its spec.expectedEpoch OR already equals
      this reservation's accepted next epoch
    APPLY spec.nextEpochs to exact local mirrors exactly once
    IF linkedOutboxID exists
      reconcile its remote acceptance/supersession and terminal state exactly once
    MARK reservation locallyReconciled
  COMMIT
  RETURN exact persisted server receipt and next epoch
END
```

### `PS-CLOUD-001` — Convert local events into durable outbox work

```text
FUNCTION cloudOutbox(
  events,
  deliverySemantics = ordinaryUpsert,
  neverIssueCloudRecordDelete = false
)
  IF neverIssueCloudRecordDelete
    REQUIRE deliverySemantics cannot materialize a Cloud record delete
  privateCloudCommandPermission = commandExecutionContext
    .requireForCurrentOperation().privateCloudCommandPermission
  IF privateCloudCommandPermission is localOnly
    RETURN []
    // The canonical local events remain authoritative. Pending disclosure or
    // opt-out creates no new cloud work and never silently backfills later;
    // explicit re-enable must review the local-only interval.
  REQUIRE privateCloudCommandPermission.intentGeneration still matches its
    effective preference/barrier snapshot; its shared fence remains held through
    the enclosing local transaction and outbox enqueue
  acceptedEvents = []
  FOR event IN asArray(events)
    scope = classifyEventScope(event)
    IF scope == deviceOperational
      RAISE InvalidCloudDeliveryScope(event.kind)
    IF scope == canonicalLocal OR isPrivateCloudSyncable(event) == false
      CONTINUE
    acceptedEvents += event
  IF acceptedEvents is empty RETURN []
  IF privateCloudCommandPermission is reconciliationPendingCommandLease
    activeBinding = storeCoordinator.activeBinding()
    RETURN acceptedEvents.enumerated().map { index, event IN
      BarrierPausedCloudIntent(
        reconciliationPlanID = privateCloudCommandPermission.planID,
        intentGeneration = privateCloudCommandPermission.intentGeneration,
        eventReference = event,
        causalSequence = index,
        accountNamespace = activeBinding.accountNamespace,
        storeBindingID = activeBinding.id,
        storeGeneration = activeBinding.generation,
        state = blockedByReenableReconciliation,
        never runnable as an ordinary outbox entry until exact barrier adoption
      )
    }
  cloudBinding = cloudBindingStore.activeForCurrentStore()
  IF cloudBinding is absent
    RETURN []  // local-only data needs a later explicit reviewed seed
  registration = ensureLocalRegistrationIdentityForCommand(
    deviceState,
    stableAccountControlNamespace(cloudBinding.accountNamespace)
  )
  IF registration is RegistrationRecoveryRequired
    RETURN acceptedEvents.map { event IN
      DeferredRegistrationRecoveryIntent(
        eventReference = event,
        exact account/store/cloud binding and event digest,
        exactBlockedTupleAndReceiptOrMissingKeyEvidence = registration,
        state = blockedNeedsReviewedRegistrationRecovery,
        never deliverable/rebindable as an ordinary outbox entry
      )
    }
    // After reviewed re-registration, a new operation may reference the same
    // immutable canonical event under the new tuple. It preserves this blocked
    // evidence and never edits/re-signs an old outbox entry.
  activeBinding = storeCoordinator.activeBinding()
  RETURN acceptedEvents.enumerated().map { index, event IN
    DeferredOutboxIntent(
      eventReference = event,
      causalSequence = index,
      destination = privateCloud,
      accountNamespace = activeBinding.accountNamespace,
      storeBindingID = activeBinding.id,
      storeGeneration = activeBinding.generation,
      cloudWriteGeneration = cloudBinding.writeGeneration,
      controlZoneID = cloudBinding.controlZoneID,
      originDeviceRegistrationID = registration.id,
      originDeviceRegistrationGeneration = registration.generation,
      originRegistrationStateAtCommit = registration.state,
      expectedControlEpochs = cloudControlEpochStore.currentFor(
        event account, aggregate, tombstone, and cloud-generation scopes
      ),
      requestedControlEpochTransition = event.declaredControlEpochTransition?,
      aggregateID = event.aggregateID,
      baseRevision = event.baseRevision,
      payloadPolicy = privateCloudPayloadPolicy.with(
        deliverySemantics,
        neverIssueCloudRecordDelete
      )
    )
  }
END
```

After `EventFactory.finalize`, `OutboxFactory.finalize` resolves each event
reference, computes `outboxID = hash(destination, eventID)`, freezes the payload
digest/dependencies, and initializes pending lease state. The outbox deduplicates
by `outboxID`, not by the parent command ID. A command
that emits completion, progress, and Logbook events therefore persists all
three exactly once while retaining their common causal operation and order.
`enqueueIfAbsent(item)` persists the complete destination, payload reference,
digest, dependencies, base revision, and lease state; the same ID with a
different immutable payload is quarantined rather than treated as a duplicate.

The selected explicit sync adapter uses the durable outbox. Managed SwiftData
sync cannot replace it or bypass its idempotency, account separation, tombstone,
conflict, observability, and repair contracts.

```text
JOB deliverPrivateCloudOutboxEntry(outboxID)
  replicationPermission = acquirePrivateCloudReplicationPermission()
  IF replicationPermission is paused
    RETURN paused without acquiring an outbox lease or performing network work
  DEFER replicationPermission.release()
  entry = outbox.acquireLease(outboxID)
  REQUIRE replicationPermission.intentGeneration still matches the effective
    enabled preference
  // Receipt adoption is the first network/control action. It needs only the
  // immutable outbox metadata, never the live payload, current key, current
  // registry state, or current epoch. This is what closes response-loss races.
  acceptedResult = TRY privateCloudControlPlane
    .fetchTransitionReceiptByDeterministicID(
    accountControlNamespace = stableAccountControlNamespace(
      entry.accountNamespace
    ),
    zoneID = entry.controlZoneID,
    stableOperationKey = hash(
      "DownTimed.OutboxTransition.v1",
      stableAccountControlNamespace(entry.accountNamespace)/entry.controlZoneID/
        entry.storeBindingID/entry.storeGeneration/entry.cloudWriteGeneration/
        entry.outboxID
    )
  )
  IF acceptedResult is retryable/auth failure
    preserve entry unchanged, RELEASE outbox lease, and RETURN retryable; never
      treat an unavailable receipt query as proof of nonacceptance
  accepted = acceptedResult.valueOrNone
  IF accepted exists
    REQUIRE accepted authenticated immutable linked-outbox ID, account/store/
      cloud binding, payload/dependency/base/epoch-resolution/transition digests,
      operation kind, and server mutation receipt exactly match entry; otherwise
      quarantine as operation-key collision/corruption
    controlTransitionLedger.attachOrAdoptAcceptedOutboxReceipt(entry, accepted)
    TRANSACTION
      REQUIRE exact owning binding is active OR an authenticated quarantine/
        replacement receipt preserves this old outbox; never apply it to a new
        store/account generation
      reconcile accepted content/control revisions and exact epoch mirrors in
        that owner/control ledger, ACK this outbox exactly once, and mark its
        transition locallyReconciled without materializing deleted source payload
    COMMIT
    RELEASE outbox lease
    RETURN accepted
  ACQUIRE store execution fence for entry.storeBindingID
  TRY
    binding = storeCoordinator.activeBinding()
    REQUIRE binding.accountNamespace == entry.accountNamespace
    REQUIRE binding.id == entry.storeBindingID
    REQUIRE binding.generation == entry.storeGeneration
    cloudBinding = cloudBindingStore.requireExactActiveForStoreBinding(
      binding.id,
      binding.generation,
      entry.accountNamespace
    )
    REQUIRE cloudBinding.activeWriteGeneration == entry.cloudWriteGeneration
    accountControlNamespace = stableAccountControlNamespace(
      entry.accountNamespace
    )
    origin = deviceState.requireExactRegistrationWithoutRequiringKey(
      entry.originDeviceRegistrationID,
      entry.originDeviceRegistrationGeneration,
      accountControlNamespace
    )
    // Registration ownership is account-scoped and survives cloud-content
    // generation replacement. The entry's cloud generation is operation context
    // already checked above, never part of registration identity.
    IF origin.state == pendingLocal
      activationOutcome = registerOrRefreshDeviceControlPlane(
        deviceState,
        requiredRegistrationTuple = entry exact origin tuple,
        requiredAccountControlNamespace = accountControlNamespace
      )
      MATCH activationOutcome
        RegistrationActivationReplannedBeforeAcceptance:
          preserve same entry/origin ID and RESCHEDULE after local verifier-plan CAS;
          RETURN retryable without creating a second outbox
        RegistrationAdmissionClosed:
          MARK entry blockedByControlEpoch and ENQUEUE device-global control
            bootstrap for exact old binding; RETURN blocked
        RegistrationRecoveryRequired | ActiveRegistrationKeyLost:
          MARK entry blockedNeedsReviewedRegistrationRecovery with exact tuple/
            operation/receipt evidence; RETURN blocked without rebinding/re-signing
        adopted retirement:
          MARK entry blockedByRetiredOrigin with exact retirement disposition;
          RETURN blocked
        accepted active receipt:
          CONTINUE
      origin = deviceState.requireExactRegistrationWithoutRequiringKey(
        entry exact origin tuple
      )
    IF origin.state in [
      activeRegistrationKeyLost,
      retirementPending,
      retired
    ]
      MARK entry blockedNeedsReviewedRegistrationRecovery with exact immutable state/
        receipt; preserve entry and RETURN blocked
    REQUIRE origin.state == active
    originKey = deviceControlKeyStore.resolveExactNonexportableKey(
      origin.opaqueKeyHandle,
      require public proof == origin.publicControlProof
    )
    IF originKey is absent
      deviceState.markExactActiveRegistrationKeyLost(
        origin,
        immutable missing/mismatched-key evidence; never substitute a key
      )
      MARK entry blockedNeedsReviewedRegistrationRecovery; RETURN blocked
    registryView = privateCloudControlPlane.refreshAuthenticatedRegistration(
      accountControlNamespace,
      cloudBinding.controlZoneID,
      origin.id,
      origin.generation
    )
    REQUIRE registryView is complete/current and says this exact generation is
      active; unknown, retirementPending past its fence, or retired fails closed
    payload = payloadPolicy.materialize(entry.payloadReference)
    REQUIRE digest(payload) == entry.payloadDigest
    controlView = privateCloudControlPlane.refreshAuthenticatedControlEpochs(
      entry.expectedControlEpochs.scopes
    )
    effectiveControlEpochs = entry.expectedControlEpochs
    IF effectiveControlEpochs contains unknownNeedsHydration
      resolution = controlEpochResolutionLedger.loadOrCreateForOutbox(
        entry.outboxID,
        controlView,
        REQUIRE authenticated complete query proves initial/open epoch and the
          event base still matches; otherwise return conflict/barrier disposition
      )
      effectiveControlEpochs = resolution.exactResolvedEpochs
    REQUIRE controlView exactly matches effectiveControlEpochs; a newer terminal/
      purge/erase barrier is a conflict/supersession path, never a stale send
    signedWriteEnvelope = canonicalCloudWriteEnvelope(
      domain = "DownTimed.CloudWrite.v1",
      origin registration ID/generation,
      account namespace hash, store binding hash/generation,
      cloud write generation,
      target zone/record/type and operation kind,
      entry.outboxID,
      payload digest,
      dependency digest,
      base revision digest,
      effective control epochs, resolution receipt digest when any, and requested
      epoch transition
    )
    nextControlEpochs =
      IF entry.requestedControlEpochTransition exists
      THEN apply its exact declared transition to effectiveControlEpochs
      ELSE effectiveControlEpochs  // ordinary write still receives a receipt
    REQUIRE replicationPermission.intentGeneration still matches the effective
      enabled preference immediately before the write boundary
    response = performControlEpochTransition(
      spec = (
        accountControlNamespace,
        controlZoneID = cloudBinding.controlZoneID,
        targetBindingScope = exact entry account/store/cloud generation,
        target = entry target record/aggregate/tombstone scopes,
        expectedEpochs = effectiveControlEpochs,
        nextEpochs = nextControlEpochs,
        mutations = exact signed content save/delete plus dependencies,
        complete mutation digest = digest(signedWriteEnvelope),
        expectedOriginRegistryRevisionStateAndRetirementFence = registryView
      ),
      ownerOperationID = entry.outboxID,
      linkedOutboxID = entry.outboxID
    )
    REQUIRE response exact deterministic transition receipt proves content,
      control epochs, and acceptance-time origin authorization committed in one
      architecture-proven same-zone/equivalent boundary. Even an ordinary write
      creates/adopts that receipt before current-origin/epoch validation, so a
      lost response followed by retirement or a barrier cannot strand or
      misclassify an already-accepted outbox entry
  CATCH account/store/cloud/registration generation changed or retired
    quarantine entry for its prior binding; do not ACK, rebind, or advance token
  CATCH control epoch advanced
    terminal candidate validly committed before this device installed the fence:
      performControlEpochTransition keyed by entry.outboxID to CAS the current
      terminal epoch to a superseding barrier, upload the preserved candidate
      and complete known candidate-set digest, adopt its server receipt, update
      the local mirror, and terminally reconcile the original outbox; old barrier
      becomes nonfinalizable and the aggregate conflict/resolution path retries
      under the higher epoch without any registered-device ACK snapshot
    restore generation validly committed before observing purge:
      performControlEpochTransition keyed by entry.outboxID to CAS purge epoch to
      the higher restore generation, upload it, adopt/reconcile the exact receipt
      and original outbox; if compactionLocked already won, preserve conflict/
      recovery evidence
    erase barrier or eraseVerified for this exact old account/cloud binding:
      atomically quarantine the entire binding's old work, not only this entry,
      and enqueue device-global `bootstrapPrivateCloudControlStateForBoundAccount`;
      never require an active content registration/pull to discover completion
    other purge work: quarantine under the dominating barrier; never retry the
      stale epoch as current
  CATCH retryable or partial cloud error
    preserve exact accepted/failed subset and retry only unverified operations
  FINALLY
    RELEASE store execution fence
    RELEASE outbox lease
END
```

### `PS-CLOUD-PULL-001` — Pull pages under one immutable binding fence

```text
JOB pullPrivateCloudChanges(
  resource,
  expectedAccountNamespace,
  expectedStoreBindingID,
  expectedStoreGeneration,
  expectedCloudWriteGeneration
)
  replicationPermission = acquirePrivateCloudReplicationPermission()
  IF replicationPermission is paused
    RETURN paused without a CloudKit query or cursor change
  DEFER replicationPermission.release()
  expectedBindingTuple = accountStoreCloud(
    expectedAccountNamespace,
    expectedStoreBindingID,
    expectedStoreGeneration,
    expectedCloudWriteGeneration
  )
  ACQUIRE pull lease keyed by every argument
  ACQUIRE store execution fence for expectedStoreBindingID
  TRY
    binding = storeCoordinator.activeBinding()
    REQUIRE binding matches expected account/store ID/generation
    REQUIRE cloudBinding.activeWriteGeneration == expectedCloudWriteGeneration
    accountControlNamespace = stableAccountControlNamespace(
      expectedAccountNamespace
    )
    localRegistration = deviceState.registrationForAccount(
      accountControlNamespace
    )
    cursor = cloudCursor.requireForExactBinding(
      resource,
      expectedAccountNamespace,
      expectedStoreBindingID,
      expectedStoreGeneration,
      expectedCloudWriteGeneration
    )

    attempt = cloudPullStaging.resumeOrCreateAttempt(
      expectedBindingTuple,
      resource,
      committedBaseToken = cursor.committedToken,
      boundedBytesAndRecordCount = privateCloudPolicy.stagingWindowLimits
    )
    provisionalFetchToken = attempt.lastStagedNextToken OR cursor.committedToken
    WHILE execution budget and staging-window budget remain
      REQUIRE replicationPermission.intentGeneration still matches the effective
        enabled preference immediately before each fetch boundary
      page = privateCloud.fetchChanges(
        resource,
        fromToken = provisionalFetchToken,
        boundedPageSize = privateCloudPolicy.pageSize
      )
      stagedPage = cloudPullStaging.validateAndStage(
        page,
        ownerLease,
        expectedBindingTuple,
        rejectUnknownOrDeviceOperationalEventScope = true,
        requireKnownNonretiredOriginDeviceRegistrationAtRecordServerFence = true,
        requireAuthenticatedOriginProofOverRecordDigest = true,
        rejectSameIDWithDifferentPayloadWithinPage = true
      )
      cloudPullStaging.checkpointProvisionalFetchToken(
        attempt,
        expectedPrior = provisionalFetchToken,
        next = page.nextToken,
        pageDigest = stagedPage.digest
      )
      provisionalFetchToken = page.nextToken
      closure = cloudPullStaging.validateRequiredRelationshipClosure(
        attempt.allStagedPages,
        existingCanonicalParents = localProjection.parentIdentities,
        explicitOptionalNullsAllowed = true
      )
      IF closure is incomplete
        IF page.moreComing AND staging-window budget remains
          CONTINUE  // fetch dependency pages under the provisional token only
        repair = cloudRelationshipRepair.resolveMissingParents(
          missingStableIDs = closure.missingStableIDs,
          exact expected binding tuple and attempt digest,
          strategyOrder = [
            boundedFetchByStableIDAcrossAllowedResourceTypes,
            boundedAuthoritativeZoneSnapshotWhenDirectFetchIsUnsupported
          ],
          keepCommittedTokenFixed = true
        )
        MATCH repair
          foundVerifiedParents:
            validate/stage parents under the same attempt owner and binding;
            RECOMPUTE closure and continue only when complete
          budgetExhaustedOrRetryable:
            CHECKPOINT exact repair strategy/cursor/missing IDs
            RETURN hydrationPartialWithCommittedTokenUnchanged
          authoritativelyAbsentOrCorrupt:
            invalidSet = cloudRelationshipRepair
              .deterministicMinimalInvalidDependentSet(
                attempt,
                repair.authoritativelyMissingOrCorruptParentEdges
              )
            REQUIRE excluding invalidSet leaves a relationship-closed remainder
            FENCED TRANSACTION
              CREATE immutable relationship quarantine revision 1 with exact
                attempt/page-chain digest, account/store/cloud/resource binding,
                committed/provisional tokens, invalid-set digest and every
                member stable ID/payload digest/record revision/server fence/
                dependency edge, missing-parent set, attempted-repair evidence/
                checkpoint, and choices [retryAuthoritativeRepair,
                quarantineExactInvalidDependentSet]
              COMPARE-AND-SET exact attempt owner from this pull lease/fence to
                that quarantine ID/revision; persist one ownership receipt
            COMMIT
            // Crash reconciliation adopts exactly the pull owner or quarantine
            // owner from the receipt. Pull cleanup cannot delete/mutate it while
            // review/task references remain; no ownerless expiry is possible.
            // Reviewed quarantine may later consume the exact invalid dependent
            // set and advance this token in one transaction; automatic retry
            // never loops forever and never invents or drops relationships.
            RETURN relationshipRepairNeedsReviewWithCommittedTokenUnchanged

      TRANSACTION
        REQUIRE storeCoordinator.activeBinding() == binding
        REQUIRE cloudBinding.activeWriteGeneration
          == expectedCloudWriteGeneration
        REQUIRE cloudCursor.committedToken(expectedBindingTuple, resource)
          == attempt.committedBaseToken
        REQUIRE attempt validates complete dependency closure and immutable
          page-digest chain through provisionalFetchToken
        controlAckIntents = []
        controlAckDeliveryTasks = []
        remoteEraseCompletionTasks = []
        localControlDispositions = []
        FOR target IN attempt.observedDestructivePurgeEraseControlTargets
          targetAckSnapshot = attempt.requireValidatedStagedAckSnapshot(
              target account-control namespace/control zone/binding/policy/
                kind/digest/publication fence
          )
          localRegistrationHistory = attempt
            .requireValidatedStagedRegistrationHistoryForInstallation(
              accountControlNamespace,
              deviceState.stableInstallationControlID
            )
          ownedRequiredGenerations = targetAckSnapshot
            .requiredRegistrationGenerations intersect
              localRegistrationHistory.exactOwnedIDGenerationVerifierSet
          IF target.kind == purgeBarrier
            atomically install the exact item-scoped purge control-epoch fence;
            later restore requires online atomic server supersession before any
              local recovery generation becomes active
          ELSE IF target.kind == eraseBarrier
            atomically install remoteEraseFrozen write-admission state for this
              exact account/store/cloud generation and quarantine every older
              source outbox/pull/job before acknowledging the target
            remoteEraseCompletionTasks += BackgroundTask(
              stable ID = hash(
                "reconcile-remote-erase-completion",
                target account control namespace/deletion generation/digest,
                deviceState.stableInstallationControlID
              ),
              kind = reconcileRemoteEraseVerified,
              bindingScope = deviceGlobal(
                whitelistedRemoteEraseCompletionForExactFrozenBinding
              ),
              state = pending,
              survives source freeze/reset only as noncontent control work
            )
          FOR requiredGeneration IN ownedRequiredGenerations
            history = localRegistrationHistory.requireExact(requiredGeneration)
            IF history has effective retirement after target publication
              localControlDispositions += target-specific authenticated
                retirement disposition for this exact required generation
            ELSE
              REQUIRE history proves activation at/before publication and has
                locally preserved key OR adoptable activation/key reservation;
                current later generation never substitutes
              controlAckIntents += ControlAckIntent(
                stable ID = hash(
                  target account-control namespace/control zone/exact binding
                    scope,
                  target registry policy/kind/digest/publication fence,
                  requiredGeneration exact ID/generation/verifier,
                  exact account/store/cloud/deletion binding tuple
                ),
                exact requiredGeneration/account-control namespace/control zone
                  and account/store/cloud/deletion target binding,
                immutable registry policy version and AckSnapshot digest,
                target publication/observed server fences,
                target-specific candidate-disposition dependencies
              )
              controlAckDeliveryTasks += BackgroundTask(
                stable ID = hash("deliver-control-ack", controlAckIntents.last.id),
                kind = deliverControlAckIntent,
                dependency = controlAckIntents.last.id,
                exact account/store/cloud/required-generation binding,
                state = pending
              )
          IF ownedRequiredGenerations is empty AND target.kind == eraseBarrier
            REQUIRE localRegistrationHistory completely proves no generation for
              this installation was active at publication, or every owned
              generation retired effectively before publication
            localControlDispositions += RemoteEraseNotRequired(
              target exact scope/digest/fence,
              authenticated never-active/prepublication-retirement history digest
            )
            QUARANTINE every pending tuple's old-binding outbox under the remote
              freeze; never promote it after the erase epoch closes admission
        FOR remote IN attempt.allStagedRecords.stableDependencyOrder
          REQUIRE remote event scope, when an event, is canonicalSyncable
          mergeRemoteChange(
            remote,
            localProjection.for(remote),
            remoteBaseStore.for(remote, expectedBindingTuple),
            syncContext = expectedBindingTuple
          )
        SAVE conflicts, events, projections, remote bases, remote erase-freeze
          receipt when applicable, controlAckIntents, controlAckDeliveryTasks,
          remoteEraseCompletionTasks, and localControlDispositions
        ADVANCE only this exact committed cursor to provisionalFetchToken
        MARK exact staged attempt consumed by its digest chain
      COMMIT
      cursor.committedToken = provisionalFetchToken
      WAKE scheduler for controlAckDeliveryTasks and remoteEraseCompletionTasks
        // optimization only
      // Launch/periodic reconciliation scans every pending ControlAckIntent and
      // recreates a missing deterministic delivery task before any target can
      // remain blocked; correctness never depends on the post-commit wakeup.
      // The same reconciliation scans every remoteEraseFrozen receipt and
      // recreates its whitelisted device-global completion task.
      IF page.moreComing == false RETURN reconciled exact counts
      attempt = cloudPullStaging.startNextWindow(
        committedBaseToken = cursor.committedToken,
        expectedBindingTuple,
        resource
      )
  CATCH binding or generation changed
    QUARANTINE staged pages for the prior binding; never advance or transplant
      their token
  CATCH expired server token
    START a separate bounded rehydration generation while keeping currently
      visible canonical data; never clear the library as a retry mechanism
  CATCH corrupt event identity or invalid page
    QUARANTINE evidence, keep committed token fixed, and expose repair
  FINALLY
    RELEASE store execution fence
    RELEASE pull lease
END
```

Relationship quarantine is not resolved by editing a flag or manually moving a
cursor. The reviewed action is a signed, expiring command over the exact staged
attempt. It either retries repair with the committed token unchanged, or
quarantines the deterministic minimal exact invalid dependent closure while
atomically consuming that attempt and advancing its token once.

```text
FUNCTION previewRelationshipQuarantineResolution(quarantineID, binding)
  quarantine = relationshipQuarantineStore.requireCurrent(quarantineID)
  attempt = cloudPullStaging.requireExactAttempt(quarantine.attemptID)
  REQUIRE quarantine.state == awaitingReviewedResolution
  invalidSet = cloudRelationshipRepair.deterministicMinimalInvalidDependentSet(
    attempt,
    quarantine.authoritativelyMissingOrCorruptParentEdges
  )
  REQUIRE invalidSet contains every staged record directly or transitively
    dependent on those invalid edges and no record whose required relationships
    can close without them
  REQUIRE excluding invalidSet leaves a complete relationship-closed remainder
  REQUIRE quarantine exact invalid-set members, each stable ID/immutable payload
    digest/record revision/server fence plus missing-parent edges, attempted
    repair evidence digest, and quarantine revision match attempt
  REQUIRE attempt binding/account/store/cloud/resource tuple == binding
  REQUIRE cloudCursor.committedToken(binding, attempt.resource)
    == attempt.committedBaseToken
  REQUIRE attempt has an immutable valid page-digest chain from
    committedBaseToken through provisionalFetchToken
  preview = signOperationalPreview(
    kind = relationshipQuarantineResolution,
    quarantineID/revision/state,
    attempt ID/digest,
    exact invalid-set digest and every member stable ID/payload digest/record
      revision/server fence plus dependency edge,
    exact missing-parent IDs and repair-evidence digest,
    committedBaseToken = attempt.committedBaseToken,
    provisionalFetchToken = attempt.lastStagedNextToken,
    exact account/store/cloud/resource binding and generations,
    choices = [retryAuthoritativeRepair, quarantineExactInvalidDependentSet],
    issuedAt = clock.now,
    expiresAt = issuedAt + repairReviewTTL
  )
  relationshipQuarantineStore.persistPreview(preview)
  RETURN preview
END

FUNCTION commitRelationshipQuarantineResolution(
  previewID,
  reviewedChoice,
  envelope
)
  reservation = cloudRepairLedger.reserveOrLoad(
    operationID = envelope.operationID,
    idempotencyKey = envelope.idempotencyKey,
    commandDigest = envelope.commandDigest,
    previewID
  )
  IF reservation is terminal RETURN reservation.exactOutcome
  preview = relationshipQuarantineStore.requireFreshSignedPreview(previewID)
  REQUIRE envelope and reviewedChoice match preview exact command digest/choice

  IF reviewedChoice == retryAuthoritativeRepair
    TRANSACTION
      COMPARE-AND-SET exact current quarantine ID/revision/state, attempt
        ID/digest, binding/generations, committed base token, and provisional
        token to the signed preview
      MARK only this quarantine retryRequested and retain every staged page,
        child payload, token, and evidence unchanged
      CREATE deterministic bounded repair task carrying quarantine ID and
        expected revision, attempt ID/digest, exact account/store/cloud/resource
        binding and generations, committed base/provisional tokens, page-chain
        digest, missing-parent set, repair-evidence base, and strategy cursor
      HANDOFF exact attempt resource ownership from this quarantine revision to
        stable task ID. Worker lease fencing tokens are separate and may rotate;
        no pull/review worker remains an owner
      MARK reservation committed with RetryScheduled receipt
    COMMIT
    WAKE repair scheduler
    RETURN RetryScheduled

  REQUIRE reviewedChoice == quarantineExactInvalidDependentSet
  TRANSACTION
    REQUIRE active account/store/cloud/resource binding and generations exactly
      match preview; a replaced account or store makes the review stale
    REQUIRE cloudCursor.committedToken(preview binding/resource)
      == preview.committedBaseToken
    REQUIRE cloudPullStaging exact attempt ID/digest, page-digest chain,
      committed base token, and provisional token match preview and remain
      unconsumed
    COMPARE-AND-SET relationship quarantine exact ID/revision/state, invalid-set
      digest and every member stable ID/payload digest/record revision/server
      fence/dependency edge, missing-parent set, and repair-evidence digest to
      preview
    REQUIRE recomputed deterministic minimal invalid dependent set equals the
      signed set exactly and excluding it leaves complete relationship closure
      for every remaining staged record; otherwise fail stale/review-again

    MERGE every remaining staged record in stable dependency order under normal
      origin-proof, control-epoch, conflict, and binding rules
    PERSIST one `DATA-RELATIONSHIP-QUARANTINE-001` canonical-local immutable
      evidence owner containing the exact set
      digest plus every member's bytes/digest/provenance/dependency edge, review
      operation, reason, and repair evidence; this is preservation for
      export/review, not a canonical delete
    CREATE every ControlAckIntent, delivery task, remote-erase freeze, and
      erase-completion poll required by the consumed nonquarantined records,
      using the same atomic rules as the normal pull commit
    ADVANCE only this resource cursor from preview.committedBaseToken to
      preview.provisionalFetchToken exactly once
    MARK exact staged attempt consumed and quarantine reviewedResolved
    MARK reservation committed with a receipt binding the old/new tokens,
      attempt digest, invalid-set digest/member fences, and resulting transaction
      revision
    RELEASE transient `DATA-CLOUD-PULL-STAGING-001` pages only after the durable
      evidence owner and merge/token receipt are both part of this commit
  COMMIT
  // A record written after provisionalFetchToken was not consumed by this
  // review and remains fetchable from the newly committed token. Any changed
  // local quarantine, attempt, set member, binding, or token makes the entire
  // command fail stale with no merge, quarantine-state change, or cursor advance.
  WAKE deterministic ACK/completion tasks created by the transaction
  RETURN reservation.exactOutcome
END

FUNCTION runRelationshipRepairTask(taskID)
  task = backgroundTaskStore.acquireOrTakeOverExpiredFencedLease(taskID)
  quarantine = relationshipQuarantineStore.requireExact(
    task.quarantineID,
    state = retryRequested,
    revision = task.expectedQuarantineRevision
  )
  attempt = cloudPullStaging.requireExactOwnedAttempt(
    task.attemptID/task.currentAttemptDigest,
    stableResourceOwner = task.id
  )
  REQUIRE every mutation/checkpoint carries the current worker lease fencing
    token; expiry F1 to takeover F2 changes worker authority but not attempt owner
  REQUIRE active binding/generations/resource, attempt committed base/provisional
    tokens, page chain, missing-parent set, and repair-evidence base exactly match
    task; otherwise TRANSACTIONALLY mark task stale and, when the same binding/
    token is still current, recompute/replace the complete invalid-set/evidence
    snapshot, hand the attempt back to a new `awaitingReviewedResolution`
    quarantine revision, invalidate the old preview, and clear `retryRequested`.
    After account/store replacement, hand it to `oldBindingQuarantine` with
    explicit export/retain/delete review because that old cursor is no longer a
    current hydration blocker. Never leave an ownerless task/state
  REQUIRE cloudCursor.committedToken(task binding/resource)
    == attempt.committedBaseToken

  repair = cloudRelationshipRepair.resumeBounded(
    attempt,
    exact checkpoint cursor and missing-parent IDs from task,
    strategyOrder = [
      boundedFetchByStableIDAcrossAllowedResourceTypes,
      boundedAuthoritativeZoneSnapshotWhenDirectFetchIsUnsupported
    ]
  )
  MATCH repair
    budgetExhaustedOrRetryable:
      COMPARE-AND-SET exact task lease/quarantine revision/attempt/token;
      checkpoint exact strategy cursor, evidence digest, and missing IDs;
      reschedule the same deterministic task; committed token stays fixed
    authoritativelyAbsentOrCorrupt:
      TRANSACTION
        REQUIRE all exact task/attempt/binding/token fences still match
        COMPUTE deterministic minimal invalid dependent set and exact member
          stable IDs/payload digests/revisions/server fences/dependency edges
        REPLACE the quarantine's complete invalid-set digest/member/edge snapshot,
          missing-parent set, repair evidence/checkpoint, and attempt digest;
          advance its revision and return state to awaitingReviewedResolution
        HANDOFF exact attempt ownership from stable task ID back to that new
          quarantine revision
        INVALIDATE every prior signed review preview for the older revision
        MARK task completedNeedsReview; keep staged pages and committed token fixed
      COMMIT
    foundVerifiedParents:
      VALIDATE fetched parent records into an immutable task-owned candidate
        buffer keyed by task operation ID; this does not yet mutate the attempt
      TRANSACTION
        REQUIRE stable task owner plus current worker lease fence and all exact
          attempt/binding/token/quarantine fences match
        DEDUPE and attach the exact verified parent buffer to the attempt;
          recompute its augmented page/evidence chain and attempt digest
        IF relationship closure remains incomplete
          atomically update task.currentAttemptDigest, strategy cursor, remaining
            IDs, and evidence checkpoint to that augmented attempt; keep task as
            sole owner and reschedule
        ELSE
          APPLY the normal pull commit in this same transaction: merge every
            staged record in dependency order; persist facts/projections/
            conflicts/control-epoch mirrors; create every exact ACK/completion
            task; advance only this cursor from base to provisional token;
            consume the exact attempt
          MARK quarantine repairedResolved and task completed with a receipt
            binding augmented attempt/page digest, old/new token, and transaction
            revision; release transient pages after the receipt commits
      COMMIT
      WAKE deterministic post-commit tasks only when the commit completed merge
  // On crash/retry, an exact consumed-attempt/cursor transaction receipt makes
  // the task adopt completion. Otherwise the fenced checkpoint resumes. It can
  // never repeat the token advance or apply a stale repair to a changed binding.
END
```

### `PS-CLOUD-002` — Merge remote facts

```text
FUNCTION mergeRemoteChange(remote, local, base, syncContext)
  REQUIRE syncContext contains expected account namespace, store binding ID,
    store generation, and cloud write generation captured by the pull lease
  REQUIRE storeCoordinator.activeBinding() matches syncContext store fields
  REQUIRE cloudBinding.activeWriteGeneration == syncContext.cloudWriteGeneration
  IF remote is tombstone
    VALIDATE remote state/generation transition and immutable barrier fields
    IF remote.revision does not dominate local.lastUserEditRevision
      RETURN conflict(deleteVersusEdit)
    MATCH remote.state
      softTrashRecoverable:
        APPLY marker while retaining policy-allowed recoverable payload/history
        SAVE remote base revision atomically
        RETURN softTrashed
      purgeRequestedBarrier:
        REQUIRE recoverablePayloadRetained == true
        CANCEL/QUARANTINE older unsent target mutations
        APPLY dominating barrier without deleting personal payload
        SAVE remote base revision and enqueue exact device control-plane ACK
          atomically
        RETURN purgeBarrierPending
      compactAntiResurrectionBarrier:
        REQUIRE local exact purgeRequestedBarrier was verified OR authenticated
          server compaction-epoch transition proof names its barrier digest and
          privacy-minimized verified-safety state; full ACK/retirement and
          retention evidence remains only in the bounded control ledger
        REQUIRE remote generation equals that barrier generation and no newer
          restore generation exists
        ATOMICALLY delete personal payload/assets through owner-scoped cleanup,
          retain only minimal identity/generation/deletion-time/verified-safety/
          horizon fields with no per-device proof, and save remote base revision
        RETURN payloadCompacted
      otherwise:
        QUARANTINE unknown or illegal tombstone state; keep token fixed

  IF entity is append-only DomainEvent
    existing = eventLedger.find(remote.eventID)
    IF existing is absent
      INSERT remote event
      projectionEngine.apply(remote event)
      SAVE remote base revision atomically
      RETURN merged
    IF digest(existing.immutablePayload) == digest(remote.immutablePayload)
      SAVE remote base revision atomically
      RETURN duplicateNoOp
    QUARANTINE both payloads as sameIDDifferentImmutablePayload
    RETURN Failure(Storage("corrupt_event_identity", recovery = exportAndRepair))

  FOR field IN changed fields
    IF local.field == base.field
      choose remote.field
    ELSE IF remote.field == base.field
      choose local.field
    ELSE IF field is set membership represented by operations
      merge add/remove operations causally
    ELSE IF one value is provider snapshot and other is user override
      choose user override
    ELSE
      CREATE field conflict(base, local, remote)

  SAVE merged projection and remote base revision atomically
END
```

Wall-clock last-write-wins is not the default conflict policy.

### `PS-CONFLICT-001` — Resolve without destroying conflict evidence

```text
FUNCTION resolveSyncConflict(conflictID, resolution, envelope)
  RETURN executeCommand(envelope) {
    conflict = conflictStore.requireOpen(conflictID)
    REQUIRE resolution in conflict.allowedResolutions
    REQUIRE conflict.target current revision is compatible with conflict.base

    MATCH resolution
      chooseLocal:
        mutation = conflict.localValue
      chooseRemote:
        mutation = conflict.remoteValue
      merge(validatedValue):
        mutation = validatedValue
      keepSeparate(reason):
        REQUIRE conflict.kind in [identity, aggregate]
        mutation = identityPlanner.keepSeparate(conflict, reason)
      keepDeleted:
        REQUIRE conflict.kind == deleteEdit
        mutation = conflict.tombstoneGeneration
      restoreAsNewGeneration:
        REQUIRE conflict.kind == deleteEdit
        mutation = deletionPlanner.restoreConcurrentEdit(conflict)

    resolutionEvent = SyncConflictResolved(
      conflictID,
      resolution,
      resultingRevision = mutation.nextRevision,
      sourceOperationID = envelope.operationID
    )
    events = mutation.semanticEvents + [resolutionEvent]
    RETURN resolutionSummary,
      events,
      cloudAndAdapterOutbox(events)
  }
END
```

The original base/local/remote evidence is immutable. A target that changed
again after the conflict was opened is re-evaluated instead of accepting a
stale choice.

### `PS-CLOUD-003` — Handle account change

```text
ON CloudAccountChanged(oldNamespace, newNamespace)
  STOP sync and background provider pushes
  PERSIST latest sync-engine state with prior account namespace
  QUARANTINE the old local store and Spotlight/widget snapshots
  CLEAR lock-screen sensitive caches
  DO NOT merge stores

  PRESENT choices:
    switchBackToOldAccount
    exportOldLocalData
    createEmptySeparateStoreForNewAccount
    reviewedSeedNewAccountUsingBackupOrImport
    discardOldQuarantineAfterVerifiedBackupAndRetentionDisclosure

  REQUIRE explicit choice before enabling writes under new namespace
  NEVER automatically merge or upload the quarantined prior-account store
END
```

### `PS-DELETE-001` — Trash, restore, and purge

```text
FUNCTION setArchiveState(entityID, archived, envelope)
  RETURN executeCommand(envelope) {
    entity = entityStore.requireNotTrashed(entityID)
    event =
      IF archived
      THEN EntityArchived(entityID, envelope.occurredAt)
      ELSE EntityUnarchived(entityID, envelope.occurredAt)
    RETURN archiveProjection.applying(event), [event], cloudOutbox(event)
  }
END

FUNCTION previewTrashEntity(entityID, dependentChoices, accountNamespace)
  binding = storeCoordinator.activeBinding()
  REQUIRE binding.accountNamespace == accountNamespace
  entity = entityStore.requireActive(entityID)
  graph = deletionPlanner.inspectSoftTrashGraph(entityID)
  REQUIRE dependentChoices explicitly resolves every noncascading dependency
  IF entity is Planner event with child tasks
    REQUIRE every child task choice is exactly one of:
      detachFromParent | moveToEvent(otherActiveEventID) | trashSeparately
    REQUIRE no implicit cascade
  IF entity is ListGroup, BudgetScenario, category, or custom field
    REQUIRE its owner-specific move/detach/retain/trash choice is explicit

  preview = TrashPreview(
    previewID = UUID(),
    entityID,
    accountNamespace,
    storeBindingID = binding.id,
    storeGeneration = binding.generation,
    baseRevisionVector = graph.revisionVector,
    dependencyDigest = digest(graph.stableIDsAndRevisions),
    previousPlacements = graph.previousPlacements,
    previousDisposition = graph.previousDisposition,
    dependentChoices,
    exactCountsByOutcome = deletionPlanner.simulate(dependentChoices).counts,
    issuedAt = clock.now,
    expiresAt = issuedAt + previewTTL
  )
  preview = signOperationalPreview(preview)
  previewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION trashEntity(previewID, envelope)
  RETURN executeCommand(envelope) {
    preview = previewStore.requireFresh(previewID)
    verifyOperationalPreview(preview, envelope)
    entity = entityStore.requireActive(preview.entityID)
    REQUIRE deletionPlanner.revisionVector(entity.id)
      == preview.baseRevisionVector
    REQUIRE deletionPlanner.dependencyDigest(entity.id)
      == preview.dependencyDigest
    dependentEvents = deletionPlanner.planExplicitDependentEvents(
      preview.dependentChoices,
      noImplicitCascade = true
    )
    trashed = EntityTrashed(
      entity.id,
      previousPlacements = preview.previousPlacements,
      previousDisposition = preview.previousDisposition,
      purgeEligibleAt = clock.now + configuredRetentionPeriod
    )
    tombstone = TombstoneCreated(
      entity.id,
      causalOperationID = envelope.operationID,
      version = nextTombstoneVersion(entity.id),
      state = softTrashRecoverable,
      recoverablePayloadRetained = true
    )
    events = dependentEvents + [trashed, tombstone]
    softTrashOutbox = cloudOutbox(
      events,
      deliverySemantics = upsertSoftTrashMarkerAndRecoverablePayload,
      neverIssueCloudRecordDelete = true
    )
    RETURN trashSummary, events, softTrashOutbox
  }
END

FUNCTION restoreEntity(entityID, envelope)
  RETURN executeCommand(envelope) {
    epoch = cloudControlEpochStore.currentFor(entityID)
    IF epoch.state in [purgeBarrier, compactionLocked]
      RETURN RestoreNeedsOnlineBarrierSupersession(
        entityID,
        no local restore event committed,
        offer cancel or explicit online restore request
      )
    trash = trashStore.requireActiveNotPurged(entityID)
    restoredPlacement =
      IF trash.previousParent still exists
      THEN trash.previousPlacement
      ELSE pile with recoveryNote("previous parent no longer exists")
    restored = EntityRestored(
      entityID,
      restoredPlacement,
      supersedesTombstoneVersion = trash.tombstoneVersion,
      nextRecoveryGeneration = trash.tombstoneVersion + 1
    )
    RETURN restoreSummary, [restored], cloudOutbox(restored)
  }
END

FUNCTION restoreAcrossObservedPurgeFence(entityID, previewID, envelope)
  preflight = reserveCommandPreflight(envelope)
  IF preflight is Failure or committed RETURN its result
  envelope = preflight.reservedEnvelope
  REQUIRE network and exact account/store/cloud binding
  preview = previewStore.requireFresh(previewID)
  REQUIRE preview names exact purge barrier/control epoch and next restore generation
  serverReceipt = performControlEpochTransition(
    spec = (
      entityID,
      expectedEpoch = preview.purgeControlEpoch,
      nextEpoch = open(
        epoch = preview.purgeControlEpoch + 1,
        recoveryGeneration = preview.nextRestoreGeneration
      ),
      mutations = restored record upsert
    ),
    ownerOperationID = envelope.operationID
  )
  RETURN executeCommand(envelope) {
    REQUIRE local control mirror equals serverReceipt accepted restore epoch and
      controlTransitionLedger exact reservation is locally reconciled
    APPLY EntityRestored at server-accepted higher generation and clear local
      purge fence; retry reuses serverReceipt/operation ID exactly once
  }
END

FUNCTION previewPermanentPurge(entityID, accountNamespace)
  binding = storeCoordinator.activeBinding()
  REQUIRE binding.accountNamespace == accountNamespace
  trash = trashStore.requireActive(entityID)
  REQUIRE trash.accountNamespace == accountNamespace
  graph = deletionPlanner.inspectOwnedAndReferencedGraph(entityID)
  preview = PermanentPurgePreview(
    previewID = UUID(),
    entityID,
    accountNamespace,
    storeBindingID = binding.id,
    storeGeneration = binding.generation,
    baseRevisionVector = graph.revisionVector,
    dependencyDigest = digest(graph.stableIDsAndRevisions),
    exactCountsByOwner = graph.counts,
    retainedHistoryAndAliasCounts = graph.retainedCounts,
    filesystemBytes = graph.ownedBytes,
    pendingSyncAndConflictCounts = graph.pendingCounts,
    lastVerifiedBackup = recoveryPointLedger.latestVerifiedAvailableBackup(
      accountNamespace,
      sourceStoreBindingDigest = hash(binding.id),
      capability = losslessRestorable,
      requireCurrentStatus = [decryptable, compatible, fullCountReconciled],
      requireCoverage = graph.stableIDsAndRevisions/counts
    ),
    retentionEligibleAt = trash.purgeEligibleAt,
    earlyPurgeAllowed = resolvedDeletePolicy.permitsExplicitEarlyPurge,
    recoveryAfterCommit = impossibleExceptExternalBackup,
    requiredTypedPhrase = localizedStableConfirmationPhrase(entityID),
    issuedAt = clock.now,
    expiresAt = issuedAt + destructivePreviewTTL
  )
  preview = signOperationalPreview(preview)
  previewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION purgeEntity(previewID, typedConfirmation, acknowledgements, envelope)
  RETURN executeCommand(envelope) {
    preview = previewStore.requireFresh(previewID)
    verifyOperationalPreview(preview, envelope)
    REQUIRE typedConfirmation == preview.requiredTypedPhrase
    entityID = preview.entityID
    trash = trashStore.requireActive(entityID)
    REQUIRE deletionPlanner.revisionVector(entityID)
      == preview.baseRevisionVector
    REQUIRE deletionPlanner.dependencyDigest(entityID)
      == preview.dependencyDigest
    REQUIRE trash.purgeEligibleAt <= clock.now
      OR preview.earlyPurgeAllowed == true
    REQUIRE acknowledgements include backupGuidance and recoveryAfterCommit
    MATCH resolvedDeletePolicy.purgeRecoveryGate
      requireVerifiedAvailableBackup:
        REQUIRE preview.lastVerifiedBackup is currently revalidated
      allowExplicitNoBackup:
        IF preview.lastVerifiedBackup is absent
          REQUIRE acknowledgements includes noRecoveryPointAfterPurge
    REQUIRE no unresolved restore or sync conflict
    REQUIRE trash.tombstoneState == softTrashRecoverable
    priorControlEpoch = cloudControlEpochStore.currentFor(entityID)
    barrierGeneration = nextTombstoneVersion(entityID)
    barrier = PurgeBarrierRequested(
      entityID,
      version = barrierGeneration,
      state = purgeRequestedBarrier,
      recoverablePayloadRetained = true,
      ackRegistryPolicyVersion = resolved DEC-DEVICE-REGISTRY-001 version,
      retentionNotBefore = max(
        trash.purgeEligibleAt,
        deletionPlanner.minimumBarrierRetentionTime
      ),
      previewDigest = preview.signedPayloadDigest,
      confirmationDigest = digest(typedConfirmation, acknowledgements),
      purgeRecoveryGate = resolvedDeletePolicy.purgeRecoveryGate,
      requiredRecoveryPointReceipt =
        IF resolvedDeletePolicy.purgeRecoveryGate ==
          requireVerifiedAvailableBackup
        THEN preview.lastVerifiedBackup.exactSafeReceiptAndDigest
        ELSE none,
      controlEpochTransition = priorControlEpoch -> purgeBarrier(
        barrierGeneration,
        immutable barrier digest
      )
    )
    cancelledOlderWork = outbox.planCancelOrQuarantineTargetMutations(
      entityID,
      olderThanTombstoneVersion = barrierGeneration,
      preserveAcceptanceEvidence = true
    )
    barrierOutbox = cloudOutbox(
      barrier,
      deliverySemantics = upsertDominatingPurgeRequestedBarrier,
      neverIssueCloudRecordDelete = true
    )
    finalizer = durableJob(
      key = hash("finalize-purge", entityID, barrierGeneration),
      payload = FinalizePermanentPurge(
        entityID,
        barrierGeneration,
        expectedAccountNamespace = envelope.accountNamespace,
        expectedStoreBindingID = envelope.storeBindingID,
        expectedStoreGeneration = envelope.storeGeneration,
        expectedCloudWriteGeneration = cloudBindingStore
          .activeForCurrentStore()?.writeGeneration
      )
    )
    RETURN PurgeCleanupPending(entityID, barrierGeneration),
      [barrier] + cancelledOlderWork.events,
      barrierOutbox + cancelledOlderWork.outboxEffects + [finalizer]
  }
END

JOB finalizePermanentPurge(
  entityID,
  barrierGeneration,
  expectedAccountNamespace,
  expectedStoreBindingID,
  expectedStoreGeneration,
  expectedCloudWriteGeneration?
)
  ACQUIRE job lease and exact account/store execution fence
  TRY
    REQUIRE storeCoordinator.activeBinding() matches expected account/store
    IF expectedCloudWriteGeneration exists
      REQUIRE cloudBinding.activeWriteGeneration
        == expectedCloudWriteGeneration
    barrier = trashStore.requireTombstone(
      entityID,
      barrierGeneration,
      state = purgeRequestedBarrier
    )
    REQUIRE all older unsent target mutations are cancelled/quarantined
    ackSnapshot =
      IF expectedCloudWriteGeneration exists
      THEN
        publication = VERIFY private cloud contains exact dominating barrier
          generation/digest and return its authenticated publication server fence
        requiredAckSnapshot(
          accountControlNamespace = stableAccountControlNamespace(
            expectedAccountNamespace
          ),
          controlZoneID = publication.controlZoneID,
          targetBindingScope = (
            expectedAccountNamespace,
            expectedStoreBindingID,
            expectedStoreGeneration,
            expectedCloudWriteGeneration,
            deletionGeneration = none
          ),
          purgeBarrier,
          barrier.immutableDigest,
          publication.serverFence,
          barrier.ackRegistryPolicyVersion
        )
      ELSE singleLocalRepositoryAckSnapshotAlreadySatisfied
    REQUIRE exactAckSnapshotSatisfied(ackSnapshot)
      OR expectedCloudWriteGeneration is absent
    REQUIRE resolved retention-safety gate is independently satisfied at
      trusted clock time
    REQUIRE no permitted restore, newer recovery generation, or unresolved
      delete/edit conflict supersedes barrier
    IF barrier.purgeRecoveryGate == requireVerifiedAvailableBackup
      recoveryRequirement = purgeControlLedger.loadOrCreateRecoveryRequirement(
        entityID,
        barrierGeneration,
        initialReceipt = barrier.requiredRecoveryPointReceipt,
        revision = 1
      )
      currentRecovery = recoveryPointLedger.acquireOrAdoptSurvivalHold(
        recoveryRequirement.currentRequiredRecoveryPointReceipt
      )
      strictRecovery = revalidateRecoveryPoint(
        currentRecovery.recoveryPointID,
        purpose = strictEraseRecovery,
        expectedSourceCoverage = barrier.exactPrePurgeCoverage,
        transientUnlockSession = currentRecovery.operationHeldTransientUnlockSession
      )
      IF strictRecovery does not exactly match ID/destination/source binding/
        content digest and is not losslessRestorable/available/decryptable/
        compatible/full-count-reconciled OR its destination cannot guarantee
        retention through finalizer completion
        MARK finalizer needsRecoveryPointReconfirmation while payload and purge
          barrier remain intact; RETURN without acquiring compaction lock
    compactionFence =
      IF expectedCloudWriteGeneration exists
      THEN performControlEpochTransition(
        spec = (
          entityID,
          expectedEpoch = barrier.purgeControlEpoch,
          nextEpoch = compactionLocked(barrierGeneration),
          mutations = publish compact-lock control state only
        ),
        ownerOperationID = hash(
          barrier.causalOperationID,
          "compact-lock",
          barrierGeneration
        )
      )
      ELSE localRepository.compareAndSetPurgeEpochToCompactionLocked(
        entityID,
        barrierGeneration
      )
    REQUIRE compactionFence is durable; if an online restore superseded first,
      stop without deleting payload or weakening the restore generation
    REQUIRE local control-epoch mirror adopted this exact compaction lock before
      `cloudOutbox(compacted)` is created; retry loads the same transition receipt
    controlSafetyReceipt = purgeControlLedger.persistOrLoadCompareAndSet(
      key = hash(entityID, barrierGeneration, barrier.immutableDigest),
      exactAckSnapshotAndTargetSpecificDispositions = ackSnapshot,
      independentRetentionProof,
      expected account/store/cloud binding,
      registryPolicyVersion = barrier.ackRegistryPolicyVersion,
      serverOrLocalCompactionFence = compactionFence,
      requiredRecoverySurvivalHold = currentRecovery?.holdReceipt,
      recoveryGateEvidence =
        IF barrier.purgeRecoveryGate == requireVerifiedAvailableBackup
        THEN recoveryRequirement.revision/digest plus currentRecovery.holdReceipt
        ELSE barrier.confirmationDigest proving resolved explicit-no-backup
          acknowledgement; no recoveryRequirement object
    )
    REQUIRE receipt is immutable, durable, and bound to this barrier; it remains
      device/control operational and is never copied into canonical payload

    childEnvelope = stableChildOperationEnvelope(
      parentOperationID = barrier.causalOperationID,
      childKey = "compact-purge:" + barrierGeneration,
      accountNamespace = expectedAccountNamespace,
      storeBindingID = expectedStoreBindingID,
      storeGeneration = expectedStoreGeneration,
      commandDigest = digest(
        entityID,
        barrierGeneration,
        barrier.immutableDigest,
        controlSafetyReceipt.bindingDigest
      )
    )
    result = executeCommand(childEnvelope) {
      REQUIRE trashStore still has exact purgeRequestedBarrier
      logSubjectSnapshots = deletionPlanner.planTombstonedLogSubjectSnapshots(
        entityID,
        barrierGeneration,
        forEverySurvivingLogEventReferencingTarget = true,
        fields = privacyPolicy.minimumHistoricalSubjectFields,
        REQUIRE stable subject ID/kind, safe historical display label/category,
          artwork-reference retention policy, exact LogEvent IDs, purge generation,
          and snapshot digest,
        REQUIRE no active-entity resolver, placement/progress/provider authority,
          credential, private note, or resurrection payload
      )
      REQUIRE logSubjectSnapshots.eventIDs exactly equal the retained referencing
        LogEvent set from the signed purge dependency graph
      purgePlan = deletionPlanner.planPayloadPurge(
        entityID,
        transition = purgeRequestedBarrier -> compactAntiResurrectionBarrier,
        REQUIRE payload deletion preserves only identity, generation, trusted
          deletion time, privacy-minimized safety state, retention horizon, and
          the explicit tombstoned-subject snapshot values owned by surviving
          LogEvents;
          per-device acknowledgement/retirement vectors remain only in the
          bounded control/job ledger
      )
      APPLY logSubjectSnapshots, database purge portion, and staged filesystem
        compensation atomically; no live subject byte is removed before every
        required snapshot is durable and digest-matched
      compacted = PurgePayloadCompacted(
        entityID,
        version = barrierGeneration,
        retainedTombstoneUntil = antiResurrectionHorizon,
        state = compactAntiResurrectionBarrier,
        deletionSafetyVerifiedAt = trusted clock time,
        perDeviceControlProof = excluded,
        retainedLogSubjectSnapshotDigest = digest(logSubjectSnapshots),
        contentDigest = none
      )
      compactOutbox = cloudOutbox(
        logSubjectSnapshots.events + [compacted],
        deliverySemantics =
          deleteLivePayloadButRetainCompactBarrierAndHistoricalSnapshots
      )
      verificationJob = durableJob(
        key = hash("verify-purge", entityID, barrierGeneration),
        dependencies = compactOutbox.ids + purgePlan.durableFilesystemJobs.ids,
        payload = VerifyPermanentPurge(
          entityID,
          barrierGeneration,
          expectedAccountNamespace,
          expectedStoreBindingID,
          expectedStoreGeneration,
          expectedCloudWriteGeneration,
          controlSafetyReceipt.id
        )
      )
      RETURN PurgePropagationPending(entityID, barrierGeneration),
        logSubjectSnapshots.events + [compacted],
        compactOutbox + purgePlan.durableFilesystemJobs + [verificationJob]
    }
    REQUIRE result committed or return retryable failure
  FINALLY
    RELEASE execution fence and job lease
END

FUNCTION previewPurgeRecoveryPointReconfirmation(entityID, barrierGeneration)
  barrier = trashStore.requireTombstone(
    entityID,
    barrierGeneration,
    state = purgeRequestedBarrier
  )
  requirement = purgeControlLedger.requireCurrentRecoveryRequirement(
    entityID,
    barrierGeneration
  )
  REQUIRE finalizer state == needsRecoveryPointReconfirmation and no compaction
    lock/payload deletion exists
  candidates = recoveryPointLedger.currentVerifiedAvailableExternalPoints(
    barrier.accountNamespace,
    capability = losslessRestorable,
    requireCurrentStatus = [decryptable, compatible, fullCountReconciled],
    requireCoverage = barrier exact pre-purge subject/dependent graph
  )
  preview = signOperationalPreview(
    exact barrier/control epoch/account/store/cloud binding and requirement
      revision/digest,
    invalid prior receipt and selectable exact candidate receipts,
    no target/scope/count/generation changes,
    issuedAt, expiresAt
  )
  previewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION reconfirmPurgeRecoveryPoint(
  entityID,
  barrierGeneration,
  signedRecoveryPreviewID,
  confirmation,
  envelope
)
  preview = previewStore.requireFreshSigned(signedRecoveryPreviewID)
  REQUIRE preview binds exact entity/barrier digest, current purge control epoch,
    account/store/cloud binding, prior invalid recovery receipt, and one newly
    verified externally surviving recovery-point ID/destination/source/content
    digest; scope and deletion counts cannot widen
  REQUIRE confirmation explicitly selects that exact recovery point
  RETURN executeDeviceControlCommand(envelope) {
    REQUIRE tombstone is still exact purgeRequestedBarrier and no compaction lock,
      restore, or newer purge generation exists
    REQUIRE revalidateRecoveryPoint(
      preview.newRecoveryPointReceipt.id,
      purpose = strictEraseRecovery,
      expectedSourceCoverage = preview.exactPrePurgeCoverage,
      transientUnlockSession = confirmation.transientUnlockSession
    ) exactly matches preview and is losslessRestorable/available/decryptable/
      compatible/full-count-reconciled
    COMPARE-AND-SET purgeControlLedger recovery requirement's current receipt/
      revision from the old preview value to the new exact receipt and next
      revision; the finalizer always loads this current field, never immutable
      barrier fallback after initialization
    RESCHEDULE the same deterministic finalizer; payload remains untouched until
      it revalidates the new receipt immediately before compaction lock
    RETURN PurgeRecoveryReconfirmed
  }
END

JOB verifyPermanentPurge(
  entityID,
  barrierGeneration,
  expectedAccountNamespace,
  expectedStoreBindingID,
  expectedStoreGeneration,
  expectedCloudWriteGeneration?,
  controlSafetyReceiptID
)
  ACQUIRE exact account/store job lease and execution fence
  TRY
    REQUIRE store binding matches every expected field
    controlSafetyReceipt = purgeControlLedger.requireExactBoundedReceipt(
      controlSafetyReceiptID,
      entityID,
      barrierGeneration,
      proves exact ACK/retirement snapshot and independent retention gate
    )
    REQUIRE controlSafetyReceipt is bound to the compact operation but remains
      device/control operational and is never copied into canonical events
    compact = trashStore.requireTombstone(
      entityID,
      barrierGeneration,
      state = compactAntiResurrectionBarrier
    )
    VERIFY every retained LogEvent that referenced entityID owns exactly one
      tombstoned-subject snapshot bound to this purge generation, their stable
      set digest equals compact.retainedLogSubjectSnapshotDigest, and none is
      accepted by an active-entity resolver
    VERIFY every owner-scoped filesystem cleanup receipt and expected absence
    IF expectedCloudWriteGeneration exists
      REQUIRE cloud generation still matches
      VERIFY remote payload is absent and exact compact barrier generation/
        immutable digest is present
    verifyEnvelope = stableChildOperationEnvelope(
      parentOperationID = compact.causalOperationID,
      childKey = "verify-purge:" + barrierGeneration,
      expected account/store fields,
      commandDigest = digest(entityID, barrierGeneration, compact.immutableDigest)
    )
    result = executeCommand(verifyEnvelope) {
      REQUIRE exact compact barrier still dominates and no payload reappeared
      verified = PurgeVerifiedRecorded(
        entityID,
        barrierGeneration,
        scope = canonicalLocal,
        deletionSafetyVerifiedAt = clock.now,
        perDeviceControlProof = excluded
      )
      RETURN PurgeVerifiedReceipt(entityID, barrierGeneration), [verified], []
    }
    IF result committed
      recoveryPointLedger.releaseSurvivalHoldAfterVerifiedPurge(
        controlSafetyReceipt.requiredRecoverySurvivalHold
      )
    RETURN result
  FINALLY
    RELEASE execution fence and job lease
END
```

Trash never destroys Logbook events or provider aliases. Purge retains the
minimum anti-resurrection tombstone plus each surviving LogEvent's explicit,
privacy-minimized tombstoned-subject snapshot; the snapshot is historical
display evidence and cannot resolve, restore, or recreate the live subject.

### `PS-ERASE-001` — Erase this device, private iCloud, or both

```text
FUNCTION previewAccountErase(scope, accountNamespace, transientUnlockSession?)
  REQUIRE scope in [thisDevice, privateICloud, thisDeviceAndPrivateICloud]
  binding = storeCoordinator.activeBinding()
  REQUIRE binding.accountNamespace == accountNamespace
  cloudBinding = cloudBindingStore.activeForCurrentStore()
  IF scope includes privateICloud REQUIRE cloudBinding exists
  controlRegistration =
    IF scope includes privateICloud
    THEN
      activationReceipt = registerOrRefreshDeviceControlPlane(deviceState)
      REQUIRE activationReceipt is authenticated active receipt; a retired
        installation first completes reviewed re-registration while account epoch
        is open, and an erase barrier/verified state remains admission-blocking
      // Private-cloud erase must have an authenticated active origin before the
      // signed preview/freeze. This is a nondestructive control-plane preflight;
      // if it cannot complete, erase preview is blocked rather than creating an
      // unsigned barrier that races registration admission.
      activeOrigin = deviceState.requireExactActiveRegistration(
        activationReceipt.registrationID/generation,
        stableAccountControlNamespace(accountNamespace)
      )
      originKey = deviceControlKeyStore.resolveExactNonexportableKey(
        activeOrigin.opaqueKeyHandle,
        require public proof == activeOrigin.publicControlProof
      )
      REQUIRE originKey exists and passes a domain-separated sign/verify self-test
        over this preview's account namespace and a fresh challenge. An active
        server tuple without its exact usable private key returns
        ActiveRegistrationKeyLost and routes to reviewed retirement/re-registration
        or resolved recovery; it cannot initiate a frozen erase
      activeOrigin
    ELSE IF cloudBinding exists
    THEN deviceState.registrationForAccount(
      stableAccountControlNamespace(accountNamespace)
    )
    ELSE none
  inventory = erasePlanner.consistentLocalAndCloudKnownInventory(binding, scope)
  neverRegisteredGenesisProof = deviceState
    .protectedStoreGenesisNeverCloudBoundAndNoRegistrationCreatedProof(
      accountNamespace,
      binding.id,
      binding.generation
    )
  controlRegistrationHistory =
    IF neverRegisteredGenesisProof exists
    THEN authenticatedEmptyLocalOnlyHistory(neverRegisteredGenesisProof)
    ELSE
      privateCloudControlPlane.fetchAuthenticatedInstallationRegistrationHistory(
        stableAccountControlNamespace(accountNamespace),
        deviceState.stableInstallationControlID
      )
      // Device erase queries even when the current cloud binding/local tuple is
      // absent. Auth/query unavailability blocks the preview; present-day absence
      // is never substituted for server-proven no-active history.
  IF controlRegistration is absent AND controlRegistrationHistory is not
    authenticatedEmptyLocalOnlyHistory
    REQUIRE its complete server-fenced history proves no active generation for
      this installation OR supplies exact effective retirement receipts for all
      prior generations. If it reveals an active generation whose local tuple/key
      is missing, RETURN RegistrationRecoveryRequired; device erase cannot preview
      or later verify by treating local absence as never-active
  recoveryPoints = recoveryPointLedger.inventoryForAccount(
    stableAccountNamespaceHash(accountNamespace)
  )
  revalidated = recoveryPoints.map { point ->
    revalidateRecoveryPoint(
      point.id,
      purpose = strictEraseRecovery,
      expectedSourceCoverage = inventory.completeSourceCoverage,
      transientUnlockSession
    ).asEligibilityResultWithoutThrowingForNonqualifyingPoint()
  }
  surviving = revalidated.filter(
    capability == losslessRestorable AND available AND decryptable AND
    compatible AND fullCountReconciled AND
    sourceCoverage == inventory.completeSourceCoverage AND
    destination survives scope
  )
  nonQualifyingRecoveryArtifacts = revalidated - surviving
  erasedWithScope = recoveryPoints.filter(destination is inside scope)
  preview = AccountErasePreview(
    previewID = UUID(),
    accountNamespace,
    storeBindingID = binding.id,
    storeGeneration = binding.generation,
    cloudWriteGeneration = cloudBinding?.writeGeneration,
    deviceControlRegistrationTuple = controlRegistration?.exactSafeTuple,
    deviceControlNoActiveGenerationProof =
      IF controlRegistration is absent
      THEN controlRegistrationHistory.completeNoActiveOrRetiredProof
      ELSE none,
    neverRegisteredGenesisProofDigest = neverRegisteredGenesisProof?.digest,
    deviceControlRegistrationHistoryDigest =
      controlRegistrationHistory.exactOwnedSetAndReceiptDigest,
    deviceControlHistoryQueryRequired =
      controlRegistrationHistory is not authenticatedEmptyLocalOnlyHistory,
    registryPolicyVersion =
      IF controlRegistration exists OR scope includes privateICloud OR
        controlRegistrationHistory is not authenticatedEmptyLocalOnlyHistory
      THEN resolved DEC-DEVICE-REGISTRY-001 version
      ELSE none,
    scope,
    deviceEraseQuarantinePolicy =
      IF scope includes thisDevice
      THEN exact resolved DEC-DEVICE-ERASE-QUARANTINE-001 version/choice/horizon
      ELSE none,
    baseRevisionVector = inventory.revisionVector,
    dependencyDigest = digest(inventory.stableIDsAndRevisions),
    exactLocalAndCloudKnownCounts = inventory.counts,
    cloudKnownInventorySnapshot = inventory.cloudKnownStableIDsRevisionsAndCounts,
    survivingRecoveryPoints = surviving.safeReceipts,
    nonQualifyingRecoveryArtifacts =
      nonQualifyingRecoveryArtifacts.safeCapabilityAndFailureReasons,
    recoveryPointsErasedWithScope = erasedWithScope.safeReceipts,
    pendingOutboxConflictImportCounts = inventory.pendingCounts,
    credentialsAndSystemProjectionCounts = inventory.deviceCounts,
    terminalLocalState =
      IF scope == privateICloud
      THEN retainedLocalOnlyUnboundWritable
      ELSE MATCH deviceEraseQuarantinePolicy.choice
        trueDeviceEraseWithoutRetainedQuarantine:
          freshEmptyUnboundAfterVerifiedCleanup
        boundedEncryptedRecoveryQuarantine:
          deviceEraseRecoveryPendingUntilExplicitOrPolicyAuthorizedQuarantinePurge,
    localClearAndRedownloadAvailable =
      scope == thisDevice AND cloudBinding is present AND private cloud is not
        selected for erase; this is a separately named command, never an erase-
        policy branch and never legal for combined/private-cloud erase,
    privateCloudPayloadState =
      IF scope == thisDevice
      THEN unchangedAndExplicitlyRestorable
      ELSE deletionPendingVerification,
    nextGeneration =
      IF scope includes privateICloud
      THEN cloudAdapter.nextDeletionGeneration(cloudBinding)
      ELSE none,
    unresolvedPolicyGates = unresolved among [
      DEC-ERASE-RECOVERY-001,
      DEC-DEVICE-ERASE-QUARANTINE-001 when scope includes thisDevice,
      DEC-ERASE-BARRIER-001 when scope includes privateICloud,
      DEC-DEVICE-REGISTRY-001 when scope includes privateICloud OR
        (scope includes thisDevice AND (
          controlRegistration exists OR controlRegistrationHistory is not
            authenticatedEmptyLocalOnlyHistory
        ))
    ],
    recoveryPossibleAfterErase = surviving is not empty,
    requiredTypedPhrase = localizedStableErasePhrase(scope, binding.id),
    issuedAt = clock.now,
    expiresAt = issuedAt + destructivePreviewTTL
  )
  preview = signOperationalPreview(preview)
  erasePreviewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION commitAccountErase(
  previewID,
  typedConfirmation,
  acknowledgements,
  envelope
)
  reservation = storeOperationLedger.reserveOrLoad(
    kind = accountErase,
    operationID = envelope.operationID,
    idempotencyKey = envelope.idempotencyKey,
    commandDigest = envelope.commandDigest,
    accountNamespace = envelope.accountNamespace,
    storeBindingID = envelope.storeBindingID,
    storeGeneration = envelope.storeGeneration,
    previewID
  )
  envelope = envelope.withOperationID(reservation.operationID)
  IF reservation.status in [committed, terminalFailed, cancelled]
    RETURN reservation.terminalOutcome

  IF reservation has no boundVerifiedErasePreviewSnapshot
    preparedFreeze = storeCoordinator
      .fetchExactPreparedAccountEraseSourceFreeze(reservation.operationID)
    IF preparedFreeze exists
      REQUIRE it is authenticated local protected-coordinator evidence bound to
        the exact reservation/idempotency/command/preview/account/store fields and
        contains the immutable verified preview snapshot, typed confirmation/
        acknowledgement digests, recovery partition, and initial typed recovery
        confirmation captured by the atomic freeze
      storeOperationLedger.adoptPreparedSourceFreezeAndBindErasePreview(
        reservation,
        sourceFreezeReceipt = preparedFreeze,
        immutableSnapshot = preparedFreeze.immutableVerifiedPreviewSnapshot,
        typedConfirmationDigest = preparedFreeze.typedConfirmationDigest,
        acknowledgementDigest = preparedFreeze.acknowledgementDigest,
        recoveryPartitionDigest = preparedFreeze.recoveryPartitionDigest,
        initialCASVersionedRecoveryConfirmation =
          preparedFreeze.initialTypedRecoveryConfirmation
      )
      // Adoption occurs before preview freshness. A crash after the source freeze
      // can therefore never strand a frozen store merely because the preview TTL
      // elapsed; a different command/confirmation digest still fails closed.

  IF reservation has no boundVerifiedErasePreviewSnapshot
    binding = storeCoordinator.activeBinding()
    REQUIRE binding.accountNamespace == envelope.accountNamespace
    REQUIRE binding.id == envelope.storeBindingID
    REQUIRE binding.generation == envelope.storeGeneration
    preview = erasePreviewStore.requireFresh(previewID)
    verifyOperationalPreview(preview, envelope)
    REQUIRE typedConfirmation exactly matches preview.requiredTypedPhrase
    REQUIRE preview.unresolvedPolicyGates is empty
    recoveryPartition = recoveryPointLedger.revalidatedStrictLosslessPartition(
      preview.scope,
      expectedSourceCoverage = preview.baseRevisionVector/dependencyDigest/
        exactLocalAndCloudKnownCounts,
      transientUnlockSession = acknowledgements.transientRecoveryUnlockSession,
      using = revalidateRecoveryPoint(purpose = strictEraseRecovery)
    )
    REQUIRE recoveryPartition exactly matches preview surviving/erased
      recovery-point digests and every surviving receipt remains
      losslessRestorable/available/decryptable/compatible/full-count-reconciled
    freshRegistrationHistory =
      IF preview.deviceControlHistoryQueryRequired
      THEN privateCloudControlPlane.fetchAuthenticatedInstallationRegistrationHistory(
        stableAccountControlNamespace(preview.accountNamespace),
        deviceState.stableInstallationControlID
      )
      ELSE
        freshGenesisProof = deviceState
          .protectedStoreGenesisNeverCloudBoundAndNoRegistrationCreatedProof(
            preview.accountNamespace,
            preview.storeBindingID,
            preview.storeGeneration
          )
        REQUIRE freshGenesisProof.digest == preview.neverRegisteredGenesisProofDigest,
          no cloud binding or registration/operation lineage exists, and proof is
          active/unconsumed at this exact store revision
        authenticatedEmptyLocalOnlyHistory(freshGenesisProof)
    REQUIRE freshRegistrationHistory exact owned-set/activation/rotation/
      retirement/no-active proof digest == preview.deviceControlRegistrationHistoryDigest
    MATCH resolvedDecision(DEC-ERASE-RECOVERY-001)
      requireProtectedSurvivingRecoveryPoint:
        REQUIRE preview.survivingRecoveryPoints is not empty
        recoveryChoice = protectExactRecoveryPoints(
          acknowledgements.selectedRecoveryPointIDs OR all preview surviving,
          REQUIRE nonempty exact subset and every selected receipt is currently
            losslessRestorable, available, decryptable with transient proof,
            compatible, full-count-reconciled, complete-source-covering, and has
            disclosed destination survival
        )
      allowProceedWithoutProtectedRecoveryPoint:
        REQUIRE acknowledgements.recoveryChoice is exactly one of:
          protectExactRecoveryPoints(nonempty exact subset of preview surviving)
          | proceedWithoutRecovery(
              typed no-survivor acknowledgement when none survive,
              OR typed available-but-unprotected acknowledgement when points exist
            )
        recoveryChoice = acknowledgements.recoveryChoice

    // This is the destructive linearization point. Validation before it is only
    // advisory. The exact revision/dependency/recovery bases are re-read while
    // ordinary writes are atomically fenced, so no command can enter between
    // validation and the inventory that the operation owns.
    freezeReceipt = storeCoordinator.atomicPrepareAccountEraseSourceFreeze(
      reservation,
      expectedBinding = (
        preview.accountNamespace,
        preview.storeBindingID,
        preview.storeGeneration
      )
    ) {
      REQUIRE reservation current lease owner and fencing token
      REQUIRE active binding exactly matches expectedBinding
      REQUIRE erasePlanner.currentRevisionVector(preview.scope)
        == preview.baseRevisionVector
      REQUIRE erasePlanner.currentDependencyDigest(preview.scope)
        == preview.dependencyDigest
      IF preview.scope includes privateICloud
        REQUIRE cloudBindingStore.activeForCurrentStore().writeGeneration
          == preview.cloudWriteGeneration
      REQUIRE deviceState.registrationForAccount(
        stableAccountControlNamespace(preview.accountNamespace)
      )?.exactSafeTuple == preview.deviceControlRegistrationTuple
      REQUIRE deviceState.protectedAuthenticatedRegistrationHistoryDigest(
        stableAccountControlNamespace(preview.accountNamespace)
      ) == preview.deviceControlRegistrationHistoryDigest
      REQUIRE freshRegistrationHistory digest/no-active proof still equals the
        signed preview and any local protected mirror used by the freeze
      IF preview.deviceControlHistoryQueryRequired == false
        REQUIRE exact never-registered genesis proof remains active/unconsumed and
          the atomic boundary still has no cloud binding, local registration, or
          registration-operation lineage; otherwise write no freeze
      REQUIRE deviceRegistrationOperationLedger has no in-flight activation,
        rotation, or retirement attempt for the exact preview tuple, OR first
        adopts its authenticated accepted receipt and invalidates this preview
      REQUIRE recoveryPointLedger.revalidatedStrictLosslessPartition(
        preview.scope,
        expected complete source coverage,
        acknowledgements.transientRecoveryUnlockSession,
        using = revalidateRecoveryPoint(purpose = strictEraseRecovery)
      ) exactly matches recoveryPartition
      ATOMICALLY in the source write-admission boundary:
        IF preview.scope includes privateICloud
          append AccountCloudEraseRequested as the final canonical source event
            with envelope.operationID, source cloud/deletion generations,
            surviving recovery-point digests, and no-recovery acknowledgement;
          persist its canonical request receipt in the freeze receipt
        set source write state = eraseFrozen(
          reservationID,
          reservation.fencingToken,
          preview.signedPayloadDigest
        )
        block every new ordinary domain command, provider command, cloud push,
          pull merge, import publication, projection replacement, and background
          checkpoint against this source binding
        permit only compare-and-set coordinator/quarantine transitions carrying
          this reservation ID and fencing token; they cannot create/edit
          canonical person content
        acquire an exclusive local control-registration operation fence for the
          exact account/ID/generation/verifier; block new activation/rotation/
          retirement attempts while erase owns it. A server transition accepted
          before this local fence is still discovered by the barrier's exact
          registry/account-epoch CAS and forces reviewed snapshot reconciliation
        capture immutable frozen inventory with stable IDs/revisions, exact
          counts, pending-operation identities, recovery partition digest, and
          source revision/dependency digests
        capture the exact cloud write generation and current account-scoped
          registration/key handle, activation receipt, registry revision, and
          complete authenticated installation registration history/exactOwnedSet
          plus operation-fence receipt when present; the handle is opaque, the private
          key remains nonexportable in Keychain, and cleanup must remove it after
          its ACK/retirement/not-required disposition
        persist AccountEraseSourceFreezePrepared keyed by reservationID in
          crash-reconcilable binding metadata, including the immutable verified
          preview fields required for commit, typed confirmation/acknowledgement
          digests, recovery partition digest, and initial typed recovery-choice
          confirmation/receipt set; these are protected operation evidence, not
          canonical or portable data
      RETURN persisted freeze receipt
    }
    // If the atomic recheck fails, the transaction writes no freeze and the
    // caller must obtain a fresh preview. If a crash occurs after the prepared
    // receipt but before adoption below, launch/retry adopts this exact receipt;
    // it never silently reopens writes or creates a second erase operation.
    REQUIRE freezeReceipt inventory/counts/revision/dependency/recovery digests
      exactly match preview
    storeOperationLedger.adoptPreparedSourceFreezeAndBindErasePreview(
      reservation,
      sourceFreezeReceipt = freezeReceipt,
      immutableSnapshot = preview.onlyFieldsRequiredForCommit,
      typedConfirmationDigest = digest(typedConfirmation),
      acknowledgementDigest = digest(acknowledgements),
      recoveryPartitionDigest = digest(recoveryPartition),
      initialCASVersionedRecoveryConfirmation = (
        revision = 1,
        typed recoveryChoice,
        selected exact safe receipts when protected,
        explicit-no-recovery acknowledgement digest otherwise
      )
    )
  ELSE
    preview = storeOperationLedger.requireBoundVerifiedErasePreview(reservation)
    REQUIRE digest(typedConfirmation)
      == reservation.typedConfirmationDigest
    REQUIRE digest(acknowledgements) == reservation.acknowledgementDigest
    // Source data may already be read-only, reset, or partly deleted. A retry
    // resumes immutable checkpoints and must not demand a fresh preview or
    // recompute counts from a destroyed store.

  freezeReceipt = storeOperationLedger.requireAdoptedSourceFreeze(reservation)
  REQUIRE source binding is still eraseFrozen by this reservation OR the exact
    device reset/cloud-retirement checkpoint proves that this reservation
    already advanced beyond the source store

  IF preview.scope includes privateICloud
    IF reservation.cloudDeletionControlPlan is absent
      cloudPlan = planPrivateCloudEraseControlFromFrozenInventory(
        frozenInventory = freezeReceipt.immutableInventory,
        accountNamespace = preview.accountNamespace,
        deletionGeneration = preview.nextGeneration,
        sourceCloudWriteGeneration = preview.cloudWriteGeneration,
        registryPolicyVersion = preview.registryPolicyVersion,
        includeAppOwnedCloudDocumentsAndBackups = true
      )
      storeOperationLedger.atomicHandoff(reservation) {
        STORE immutable cloud deletion control plan, frozen preview/inventory
          digests, generation, zone/container IDs, safe account binding, retry
          policy, immutable registry policy version, authoritative post-barrier
          inventory query, and minimal
          noncontent erase-barrier contract outside the canonical store
        REQUIRE control-plan scope and frozen counts match preview
        MARK cloud deletion work preparedNotRunnable while the source is already
          safely frozen and before any reset or payload destruction
      }
    IF reservation.canonicalRequestReceipt is absent
      requestReceipt = freezeReceipt.requireCanonicalRequestReceipt(
        operationID = envelope.operationID,
        sourceCloudWriteGeneration = preview.cloudWriteGeneration,
        deletionGeneration = preview.nextGeneration
      )
      storeOperationLedger.attachCanonicalRequestReceipt(
        reservation,
        requestReceipt
      )
    IF reservation.cloudDeletionState == preparedNotRunnable
      cloudAdapter.retireLocalWriteGenerationAndQuarantineOutbox(
        accountNamespace = preview.accountNamespace,
        storeBindingID = preview.storeBindingID,
        throughCloudWriteGeneration = preview.cloudWriteGeneration,
        deletionGeneration = preview.nextGeneration
      )
      storeOperationLedger.activatePreparedCloudDeletion(reservation)
    KEEP the source store under this operation's read-only write-admission freeze
      until cloud deletion is verified or the person explicitly chooses device
      erasure separately; no ordinary writer may bypass it

  IF preview.scope includes thisDevice
    REQUIRE device-level private-cloud handoff and canonical request receipt
      are durable when both were chosen
    IF preview.deviceEraseQuarantinePolicy.choice ==
      boundedEncryptedRecoveryQuarantine
      quarantineReceipt = storeOperationLedger
        .fetchOrReserveDeviceEraseQuarantineReceipt(reservation)
      IF quarantineReceipt is not verified
        artifact = deviceEraseQuarantineStore.streamEncryptAndFsync(
          source = freezeReceipt.immutableLocalInventory,
          deterministic owner/artifact ID,
          nonexportable quarantine key reserved for this artifact only,
          exact source IDs/counts/content digest and bound horizon/policy version
        )
        REOPEN/decrypt-verify artifact in bounded streaming mode; reconcile every
          source ID/count/digest and prove no plaintext fragment remains
        quarantineReceipt = storeOperationLedger
          .attachVerifiedDeviceEraseQuarantineIfAbsent(
            reservation,
            artifact exact ID/path bookmark/bytes/digest/key handle/created-at/
              purge-eligible-at/policy version
          )
      preResetQuarantineVerification = deviceEraseQuarantineStore
        .reopenDecryptAndVerifyExact(
          quarantineReceipt exact owner/artifact ID/path bookmark/bytes/digest/key
            handle/policy/horizon,
          freezeReceipt immutable source IDs/counts/content digest,
          bounded streaming with no plaintext fragment
        )
      IF preResetQuarantineVerification failed while frozen source remains
        CLEAN owner-scoped invalid artifact/key/temp
        replacementArtifact = deviceEraseQuarantineStore.streamEncryptAndFsync(
          source = freezeReceipt.immutableLocalInventory,
          same deterministic owner/artifact lineage with next fenced artifact revision,
          new nonexportable quarantine key scoped only to replacement revision,
          exact source IDs/counts/content digest and bound horizon/policy version
        )
        quarantineReceipt = storeOperationLedger
          .compareAndSetReplacementDeviceEraseQuarantine(
            reservation,
            expected failed artifact revision/digest,
            replacementArtifact exact metadata
          )
        preResetQuarantineVerification = deviceEraseQuarantineStore
          .reopenDecryptAndVerifyExact(
            quarantineReceipt exact fields,
            freezeReceipt immutable source IDs/counts/content digest,
            bounded streaming with no plaintext fragment
          )
      REQUIRE preResetQuarantineVerification succeeds and its exact current receipt
        is durable immediately before
        invalidating the source binding or deleting plaintext. Crash retry reopens
        and revalidates the adopted artifact; an old `verified` flag alone is never
        sufficient
    IF reservation.deviceResetState not in [requested, cleanupPending, verified]
      storeOperationLedger.atomicReset {
        REQUIRE current fencing token and exact source binding OR recognize the
          exact fresh binding already installed by this reservation
        IF bounded quarantine selected
          REQUIRE exact preResetQuarantineVerification artifact revision/digest/key/
            source-count receipt remains current in this same coordinator CAS
        MARK DeviceResetRequested; do not use a verified-completion label
        invalidate approved widgets/App Group projections when present,
          Spotlight, notifications,
          canonical-store background jobs, and active store binding
        apply exactly preview.deviceEraseQuarantinePolicy;
          a retained quarantine is an explicit recovery-pending state with exact
          ID/created-at/purge-eligible-at/bytes/digest/key handle and is not erased
        install a deterministic fresh empty unbound store
        consume the old store's exact never-registered genesis proof when present;
          create a new proof for the fresh store only when complete protected lineage
          plus an authenticated server-history result prove this installation/account
          has never had any cloud binding, pending/accepted registration, registration-
          operation receipt, or restored/inherited authority and the old active proof
          is consumed in this same reset. A preserved/retired/lost-key registration
          creates no proof even when no new target reservation is selected; never
          infer eligibility from current absence or copy the old proof. Execute the
          sole `createGenuinelyNewLocalOnlyStoreAndGenesisProof` producer contract as
          this coordinator transaction's store/proof substep using the reset operation
          ID and predecessor consumption receipt—never a second/nested creation
        enqueue durable owner/generation-scoped cleanup for ordinary integration,
          import, and private-feed Keychain items; whenever an active/pending
          account-scoped registration exists, preserve only its exact
          nonexportable device-control proof key referenced by the nonsecret
          protected reservation until ACK/retirement/not-required disposition,
          then delete and verify it
        publish coordinator progress into the fresh store as a read-only projection
      }

  IF preview.scope == thisDevice
    storeOperationLedger.releaseLeaseForContinuation(reservation)
    RETURN DeviceEraseCleanupPending(
      reservation.id,
      reservation.freshStoreBinding
    )

  storeOperationLedger.releaseLeaseForContinuation(reservation)
  RETURN erasePendingReceipt(reservation); never report private-iCloud
    completion until the device-level coordinator has delivered every deletion
    batch and verified an empty/expected account inventory
END

FUNCTION previewBoundedDeviceEraseQuarantinePurge(reservationID)
  reservation = storeOperationLedger.requireReservationSelectingScope(
    reservationID,
    thisDevice
  )
  deviceScopeState = reservation.selectedScopeState(thisDevice)
  REQUIRE deviceScopeState in [
    deviceEraseRecoveryPending,
    recoveredToLocalOnlyByExplicitChoice
  ]
  IF deviceScopeState == recoveredToLocalOnlyByExplicitChoice
    REQUIRE exact recovery receipt plus active restored local-only binding ID/
      generation/provenance marker (or protected later-replacement lineage) still
      verify; current content digest may differ because recovered data is writable.
      This preview removes only the retained artifact/key, never current restored data
  quarantine = reservation.requireExactBoundedEncryptedRecoveryQuarantine()
  REQUIRE reservation.boundDeviceEraseQuarantinePolicy.choice ==
    boundedEncryptedRecoveryQuarantine
  inspection = deviceEraseQuarantineStore.inspectExactOwnerArtifactAndKey(
    quarantine ID/bytes/content digest/key handle and original frozen source counts
  )
  preparedRecoveryTarget = storeOperationLedger
    .loadVerifiedQuarantineRecoveryTargetForReservation(reservation)
    IF deviceScopeState == deviceEraseRecoveryPending ELSE none
  unclaimedTargetInspection = restoreCoordinator
    .inspectEveryOwnerScopedUnclaimedTargetForRecoveryPlan(
      reservation.id,
      deterministic recovery target plan identity
    )
    IF deviceScopeState == deviceEraseRecoveryPending ELSE none
  REQUIRE at most one complete target digest matches the deterministic plan; any
    different/duplicate owner target is corruption and enters signed cleanup evidence
  targetInspection =
    IF preparedRecoveryTarget exists
    THEN restoreCoordinator.inspectReservationOwnedTarget(
      preparedRecoveryTarget exact owner/ref/digest/counts/binding/generation
    )
    ELSE IF unclaimedTargetInspection has one complete verified exact target
    THEN validAdoptableUnclaimed(unclaimedTargetInspection.exactTarget)
    ELSE absent
  IF deviceScopeState == deviceEraseRecoveryPending AND targetInspection is valid
      preview = signOperationalPreview(
        mode = resumePreparedQuarantineRecoveryTarget,
        action = restoreAsNewLocalOnlyStore,
        reservation/recovery target/source/quarantine digests and current fresh
          empty binding revision,
        disclosure that verified recovery data already exists and can be switched
          local-only without the lost artifact; no damage/purge is offered first,
        required typed phrase, issuedAt, expiresAt
      )
      erasePreviewStore.persistOperationalPreview(preview)
      RETURN preview
  IF deviceScopeState == deviceEraseRecoveryPending AND preparedRecoveryTarget exists AND
    (targetInspection is missing OR corrupt) AND inspection is valid
    preview = signOperationalPreview(
      mode = rebuildPreparedRecoveryTargetFromIntactQuarantine,
      action = restoreAsNewLocalOnlyStore,
      exact failed prepared-target owner/revision/digest and intact quarantine
        verification/source counts,
      disclosure that the prepared copy failed but the retained encrypted recovery
        still verifies; clean only the failed target revision and rebuild the same
        deterministic target plan before any purge is offered,
      required typed phrase, issuedAt, expiresAt
    )
    erasePreviewStore.persistOperationalPreview(preview)
    RETURN preview
  IF inspection is missing OR corrupt
    preview = signOperationalPreview(
      mode = reconcileQuarantineLostOrCorrupt,
      reservation ID/revision and original erase scope/source/count digest,
      immutable expected quarantine ID/path-owner lineage/bytes/digest/key handle,
      exact observed missing/corrupt bytes/key/fragments and safe failure digest,
      prepared-target absent/missing/corrupt status and safe digest,
      exact owner-scoped incomplete/unclaimed recovery-target files/checkpoint digests
        that must be removed by this disposition,
      proof no non-quarantine source payload remains,
      truthful terminal disposition = quarantineLostOrCorruptNotRecovered,
      required typed acknowledgement that retained recovery is unavailable and
        owner-scoped remnants/key will be removed,
      issuedAt, expiresAt
    )
    erasePreviewStore.persistOperationalPreview(preview)
    RETURN preview
  verification = inspection.requireVerifiedExact()
  REQUIRE no non-quarantine source payload remains
  preview = signOperationalPreview(
    reservation ID/revision and original erase scope/source/count digest,
    bound quarantine policy version/horizon, quarantine ID/revision/bytes/digest/
      created-at/purge-eligible-at and current verification receipt,
    current exact external recovery partition/evidence,
    exact owner-scoped incomplete/unclaimed recovery-target file/checkpoint set and
      cleanup digest; no active/adopted recovered target may be included,
    remaining child = quarantine purge only,
    required typed phrase stating app-retained local recovery will end,
    issuedAt, expiresAt
  )
  erasePreviewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION reconcileLostOrCorruptBoundedDeviceEraseQuarantine(
  reservationID,
  signedPreviewID,
  typedAcknowledgement
)
  reservation = storeOperationLedger.acquirePhaseLease(
    reservationID,
    phase = deviceQuarantineDamageReconciliation
  )
  TRY
    priorDeviceScopeState = reservation.selectedScopeState(thisDevice)
    REQUIRE priorDeviceScopeState in [
      deviceEraseRecoveryPending,
      recoveredToLocalOnlyByExplicitChoice
    ]
    preview = erasePreviewStore.requireFreshSigned(signedPreviewID)
    REQUIRE preview.mode == reconcileQuarantineLostOrCorrupt and exactly binds the
      reservation/policy/source/quarantine lineage, observed damage/absence, and
      typedAcknowledgement; intact artifacts cannot enter this branch
    current = deviceEraseQuarantineStore.inspectExactOwnerArtifactAndKey(
      preview expected owner/path/key/artifact
    )
    REQUIRE current is still missing/corrupt in the same safe class; if intact,
      require a fresh recovery-or-purge preview instead
    IF priorDeviceScopeState == deviceEraseRecoveryPending
      currentTargets = restoreCoordinator
        .inspectEveryClaimedAndUnclaimedOwnerTargetForRecoveryPlan(
          reservation.id,
          preview exact deterministic target-plan identity/revisions/digests
        )
      REQUIRE currentTargets exact complete/failed/absent set and failure digests
        equal preview; otherwise require a fresh two-copy disposition preview
      IF any current target is complete/valid
        RETURN RecoveryTargetAvailableRequireResume; never record recovery lost
      FOR failedTarget IN currentTargets
        CLEAN and verify only its exact owner-scoped files/checkpoint and record the
          failed prepared/unclaimed revision; a later retry cannot adopt it
    ELSE
      REQUIRE exact recovery receipt and active recovery target binding/generation/
        provenance lineage remain valid; preserve the active store and all later edits
    DELETE and verify every owner-scoped corrupt fragment plus only the exact
      quarantine key reservation; never touch another recovery point or key
    storeOperationLedger.atomicRecordQuarantineLostOrCorruptDisposition(
      reservation,
      expected quarantine revision/digest,
      signed damage preview/acknowledgement digest,
      exact artifact/key plus pending-scope prepared/unclaimed target observed
        failures and verified-absence receipts when applicable,
      terminal wording = retained recovery was lost/corrupt and was not recovered,
      exact verified-absence receipt satisfies the pending erase's final quarantine
        child OR closes only the retained artifact when already recovered
    )
    IF priorDeviceScopeState == recoveredToLocalOnlyByExplicitChoice
      PRESERVE exact device recovery receipt, overall composite state/pending cloud
        sibling, and restored local-only target;
      RETURN RecoveredDeviceQuarantineArtifactLostOrCorruptReconciled
    ENQUEUE same device cleanup job; RETURN DeviceEraseCleanupPending
  FINALLY
    storeOperationLedger.releasePhaseLeaseIfOwner(
      reservation,
      deviceQuarantineDamageReconciliation
    )
END

FUNCTION previewBoundedDeviceEraseQuarantineRecovery(
  reservationID,
  action,
  destinationAndProtectionPolicy?
)
  REQUIRE action in [restoreAsNewLocalOnlyStore, exportProtectedRecoveryArchive]
  reservation = storeOperationLedger.requireReservationSelectingScope(
    reservationID,
    thisDevice
  )
  REQUIRE reservation.selectedScopeState(thisDevice) == deviceEraseRecoveryPending
  quarantine = reservation.requireExactBoundedEncryptedRecoveryQuarantine()
  verification = deviceEraseQuarantineStore.reopenAndVerifyExact(
    quarantine exact owner/ID/bytes/content digest/key handle,
    reservation frozen source IDs/counts/schema/account hash/policy
  )
  REQUIRE verification succeeds; missing/corrupt routes to the truthful damage
    reconciliation preview and never pretends recovery or user-authorized purge
  deterministicTargetPlanIdentity = hash(
    "device-quarantine-recovery-target-v1",
    reservation.id,
    quarantine/source digest
  )
  targetPlanState = storeOperationLedger.inspectQuarantineRecoveryTargetPlan(
    deterministicTargetPlanIdentity
  )
  targetInspections = restoreCoordinator
    .inspectEveryClaimedAndUnclaimedOwnerTargetForRecoveryPlan(
      reservation.id,
      deterministicTargetPlanIdentity
    )
  IF targetInspections contains multiple complete targets with different digests OR
    any target outside the deterministic owner/binding/generation plan
    RETURN RecoveryTargetConflictBlocked(
      exact safe target revisions/digests; create no target and delete nothing
    )
  targetCleanupSet = targetInspections.incompleteOrCorrupt exact owner/revision/
    path/failure digests; one complete exact target, if present, is resumable and
    excluded from cleanup
  current = storeCoordinator.activeBindingAndRevision()
  IF action == restoreAsNewLocalOnlyStore
    REQUIRE current is the exact fresh empty unbound store installed by this erase,
      remains empty/unchanged, and has no cloud generation or runnable outbox. If it
      has later person data, offer protected export followed by ordinary reviewed
      restore merge; never overwrite it
  ELSE
    REQUIRE destinationAndProtectionPolicy is outside the quarantine artifact and
      provides the resolved portable protection/recovery disclosure
  preview = signOperationalPreview(
    reservation ID/revision, original erase scope/source binding/counts/digest,
    bound quarantine policy/horizon and exact verified artifact/key receipt,
    deterministic target-plan identity/state, one resumable exact target when any,
      and exact claimed/unclaimed targetCleanupSet/digest or proved-empty set,
    action, current active binding/revision/readiness,
    destination safe stable identity/protection digest when exporting,
    disclosure that restore creates a new local-only generation with no source
      cloud token, device registration, ACK authority, or automatic cloud merge,
    disclosure that export does not restore or complete device erasure,
    required typed phrase, issuedAt, expiresAt
  )
  erasePreviewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION reconcilePreparedRecoveryTargetRevisionCleanup(
  targetPlan,
  progress,
  preparedCleanup
)
  existing = storeOperationLedger.fetchTargetRevisionCleanupAbsenceReceipt(
    progress,
    preparedCleanup.id
  )
  IF existing exists
    REQUIRE it exactly binds target plan/owner/revision/path/prior digest/failure and
      a prior verified absence; it is historical evidence, not permission to skip a
      current filesystem inspection
  REQUIRE preparedCleanup revoked every builder capability for this exact target
    revision under the current phase-lease fencing token; an older worker cannot
    publish or recreate bytes after this point
  current = restoreCoordinator.inspectExactOwnerTargetRevision(preparedCleanup)
  IF current is present
    REQUIRE owner/path/revision/digest exactly match preparedCleanup; otherwise fail
      closed without deleting
    DELETE only that revision's files/checkpoint and verify owner-scoped absence
  ELSE
    REQUIRE exact owner/path/revision is absent and no replacement/unowned file now
      occupies it; absence after a prepared cleanup is response-loss adoption
  receipt = storeOperationLedger.attachTargetRevisionCleanupAbsenceReceiptIfAbsent(
    progress,
    preparedCleanup,
    deterministic exact absence digest
  )
  REQUIRE receipt exactly matches existing when existing was present
  RETURN receipt only after this invocation's fenced current-absence verification
END

FUNCTION commitBoundedDeviceEraseQuarantineRecovery(
  reservationID,
  signedPreviewID,
  action,
  typedConfirmation,
  destinationAndProtectionPolicy?
)
  reservation = storeOperationLedger.acquirePhaseLease(
    reservationID,
    phase = deviceQuarantineRecovery
  )
  plaintextTemp = none
  protectedTemp = none
  published = false
  TRY
    IF action == restoreAsNewLocalOnlyStore
      acceptedRecovery = storeOperationLedger
        .fetchExactAcceptedQuarantineRecoveryReceipt(reservation.id)
      IF acceptedRecovery exists
        REQUIRE it exactly binds this reservation/action/source/quarantine digest,
          new local-only target binding/generation/digest/counts, explicit choice,
          and atomic binding-switch receipt; collision fails closed
        REQUIRE active binding is the exact recovered target OR a protected later
          replacement receipt preserves it
        compositeOutcome = tryFinalizeCompositeAccountEraseOutcome(reservation)
        PUBLISH/WAKE idempotent safe terminal projection
        RETURN compositeOutcome with
          DeviceEraseRecoveryRestoredLocalOnly(acceptedRecovery)
    preview =
      IF reservation has boundQuarantineRecoveryPreview
      THEN storeOperationLedger.requireBoundQuarantineRecoveryPreview(reservation)
      ELSE erasePreviewStore.requireFreshSigned(signedPreviewID)
    REQUIRE preview exact reservation/quarantine/source/current-binding/action/
      destination/protection fields still match and typedConfirmation is exact
    storeOperationLedger.bindQuarantineRecoveryPreviewIfAbsent(
      reservation,
      preview immutable commit fields and typedConfirmation digest
    )
    IF action == exportProtectedRecoveryArchive
      destination = destinationCapabilityResolver.requireExactFromSignedPreview(
        preview.destinationSafeStableIdentity,
        destinationAndProtectionPolicy,
        require capability/bookmark identity and protection digest immutable for
          this operation; never use an ambient destination
      )
      exportOperation = storeOperationLedger.reserveOrLoadQuarantineRecoveryExport(
        stable ID = hash(
          "device-quarantine-recovery-export-v1",
          reservation.id,
          preview quarantine/source digest,
          preview destination identity/protection digest
        ),
        exact immutable preview/destination/protection/format/counts digest
      )
      existingPublication = destination.findVerifiedPublicationSidecar(
        operationID = exportOperation.id,
        commandDigest = exportOperation.immutableDigest
      )
      IF existingPublication exists
        REQUIRE sidecar is authenticated and exactly binds operation/destination/
          protection/format/source/counts/archive digest; a collision is quarantined
        storeOperationLedger.attachVerifiedQuarantineRecoveryExportOnce(
          reservation,
          existingPublication
        )
        recoveryPoint = recoveryPointLedger.reconcileVerifiedQuarantineRecoveryExport(
          deterministicDeviceReceiptID(exportOperation.id, "quarantine-recovery"),
          kind = losslessBackupCompatibleQuarantineRecoveryExport,
          capability = losslessRestorable,
          existingPublication digest/safe bookmark/exact counts/verified-at,
          fullSourceCountDigest and availability/decryptability/compatibility/
            full-count-reconciliation receipts,
          source account/store generation/digest,
          destination survival scope,
          readerContract = PS-RESTORE-001 format/schema/compatibility range
        )
        RETURN QuarantineRecoveryExported(
          existingPublication.digest,
          recoveryPoint.id;
          device erase remains recoveryPending
        )
    quarantine = reservation.requireExactBoundedEncryptedRecoveryQuarantine()
    target = none
    IF action == restoreAsNewLocalOnlyStore
      targetPlan = storeOperationLedger.reserveOrLoadQuarantineRecoveryTargetPlan(
        reservation,
        deterministic target binding ID = hash(
          "device-quarantine-recovery-target-v1",
          reservation.id,
          preview exact quarantine/source digest
        ),
        exact next monotonic generation allocated once,
        localOnlyUnbound and owner operation/recovery digest
      )
      progress = storeOperationLedger.loadOrCreateQuarantineRecoveryTargetProgress(
        targetPlan,
        bound preview target-plan state/cleanup-set digest,
        next deterministic build revision
      )
      currentTargetInspections = restoreCoordinator
        .inspectEveryClaimedAndUnclaimedOwnerTargetForRecoveryPlan(targetPlan)
      FOR previewFailure IN preview.targetCleanupSet
        preparedCleanup = storeOperationLedger.prepareTargetRevisionCleanupOnce(
          progress,
          previewFailure exact signed-preview owner/revision/path/failure fields;
            authorization does not depend on bytes still being present
        )
        reconcilePreparedRecoveryTargetRevisionCleanup(
          targetPlan,
          progress,
          preparedCleanup
        )  // deletes an exact match or adopts independently verified absence
      postBindAdditions = currentTargetInspections excluding preview cleanup set and
        the exact recorded verified target
      REQUIRE every addition is owned by this reservation/targetPlan and equals the
        progress ledger's current deterministic build revision/checkpoint. Any
        unowned path, different plan/binding/generation, or conflicting complete
        digest fails closed; operation-created post-bind progress is not a new human
        decision
      target = storeOperationLedger.loadVerifiedQuarantineRecoveryTarget(targetPlan)
      IF target exists
        targetInspection = restoreCoordinator.inspectReservationOwnedTarget(
          target exact owner/ref/digest/counts/binding/generation/checkpoint
        )
        IF targetInspection is valid
          target = targetInspection.openVerifiedTarget()
        ELSE
          failedVerified = storeOperationLedger
            .prepareFailedVerifiedTargetCleanupOnce(
              progress,
              target exact revision plus targetInspection safe failure/absence digest
            )
          reconcilePreparedRecoveryTargetRevisionCleanup(
            targetPlan,
            progress,
            failedVerified
          )
          storeOperationLedger.recordFailedPreparedRecoveryTargetRevision(
            targetPlan,
            failedVerified plus cleanup receipt
          )
          target = none  // rebuild the same deterministic plan only from intact quarantine
      IF target is absent
        unclaimed = restoreCoordinator
          .inspectCurrentBuildRevisionForRecoveryPlan(
            targetPlan,
            progress.currentBuildRevision
          )
        IF unclaimed has one complete exact valid target and no conflicting bytes
          target = storeOperationLedger
            .attachVerifiedQuarantineRecoveryTargetIfAbsent(
              targetPlan,
              unclaimed.exactTarget ref/digest/counts/source digest
          )
          target = restoreCoordinator.openReservationOwnedTarget(target.ref)
          storeOperationLedger.markBuildRevisionAttached(progress, target)
        ELSE IF unclaimed is corrupt/nonresumable
          preparedCleanup = storeOperationLedger.prepareTargetRevisionCleanupOnce(
            progress,
            unclaimed exact current-build owner/revision/failure digest
          )
          cleanupReceipt = reconcilePreparedRecoveryTargetRevisionCleanup(
            targetPlan,
            progress,
            preparedCleanup
          )
          storeOperationLedger
            .atomicCommitCurrentBuildCleanupDispositionAndAdvanceRevision(
              progress,
              expected currentBuildRevision = preparedCleanup.revision,
              exact preparedCleanup/cleanupReceipt and revoked builder fence,
              next deterministic build revision
            )
        ELSE IF unclaimed is incomplete but resumable
          REQUIRE checkpoint exactly matches progress.currentBuildRevision; later
            builder resumes it rather than allocating another target/revision
        ELSE IF unclaimed is absent AND progress has a prepared cleanup for
          currentBuildRevision, with or without an attached absence receipt
          cleanupReceipt = reconcilePreparedRecoveryTargetRevisionCleanup(
            targetPlan,
            progress,
            progress.currentBuildRevision.preparedCleanup
          )
          storeOperationLedger
            .atomicCommitCurrentBuildCleanupDispositionAndAdvanceRevision(
              progress,
              expected currentBuildRevision,
              exact prepared cleanup/cleanupReceipt and revoked builder fence,
              next deterministic build revision;
              retry adopts an already-committed transition
            )
        ELSE IF unclaimed is absent AND currentBuildRevision has a cleanup absence
          receipt but no exact prepared-cleanup lineage
          FAIL closed as corrupt progress; never rebuild a dispositioned revision
    IF action == exportProtectedRecoveryArchive OR target is absent
      verifiedStream = deviceEraseQuarantineStore.openAuthenticatedBoundedDecryptStream(
        quarantine exact ID/owner/bytes/digest/key handle,
        no plaintext file and strict size/path/schema limits
      )
    IF action == exportProtectedRecoveryArchive
      protectedTemp = backupProtection.reencryptStreaming(
        verifiedStream,
        destinationAndProtectionPolicy,
        format = PS-RESTORE-001-compatible versioned lossless backup container,
        include exact source/count/schema/checksum/compatibility/omission manifest
          plus canonical-local RelationshipQuarantineEvidence,
        never export the nonexportable quarantine key or control authority
      )
      VERIFY protectedTemp by bounded reopen/authentication/recount
      publication = destination.atomicPublishAndFsync(
        protectedTemp,
        deterministic name from exportOperation.id and signed sidecar binding
          exportOperation.immutableDigest/archive digest/format/counts,
        neverOverwriteDifferentDigest = true
      )
      published = true
      storeOperationLedger.attachVerifiedQuarantineRecoveryExportOnce(
        reservation,
        publication
      )
      recoveryPoint = recoveryPointLedger.reconcileVerifiedQuarantineRecoveryExport(
        deterministicDeviceReceiptID(exportOperation.id, "quarantine-recovery"),
        kind = losslessBackupCompatibleQuarantineRecoveryExport,
        capability = losslessRestorable,
        publication digest/safe bookmark/exact counts/verified-at,
        fullSourceCountDigest and availability/decryptability/compatibility/
          full-count-reconciliation receipts,
        source account/store generation/digest,
        destination survival scope,
        readerContract = PS-RESTORE-001 format/schema/compatibility range
      )
      RETURN QuarantineRecoveryExported(
        publication.digest,
        recoveryPoint.id;
        device erase remains recoveryPending
      )
    REQUIRE action == restoreAsNewLocalOnlyStore and active binding exact fresh empty
      binding/revision still matches preview
    IF target is absent
      builtTarget = restoreCoordinator
        .resumeOrBuildAndVerifyLocalOnlyTargetFromQuarantineStream(
        verifiedStream,
        targetPlan exact reservation-owned binding/generation,
        progress.currentBuildRevision and persisted bounded checkpoints,
        preserve canonical-local RelationshipQuarantineEvidence exactly,
        strip every source cloud token/epoch/outbox/device registration/ACK receipt/
          coordinator key and set all external delivery to explicitly disconnected
      )
      target = storeOperationLedger.attachVerifiedQuarantineRecoveryTargetIfAbsent(
        targetPlan,
        builtTarget ref/digest/counts/source digest
      )
      IF another exact target already won
        preparedCleanup = storeOperationLedger.prepareTargetRevisionCleanupOnce(
          progress,
          builtTarget exact losing revision/digest
        )
        reconcilePreparedRecoveryTargetRevisionCleanup(
          targetPlan,
          progress,
          preparedCleanup
        )
        adopt the winner
      storeOperationLedger.markBuildRevisionAttached(progress, target)
    VERIFY target source digest/counts/relationships/projections exactly match
      reservation frozen source and quarantine receipt
    FOR extra IN restoreCoordinator
      .inspectEveryOtherOwnerScopedTargetForRecoveryPlan(targetPlan, excluding target)
      REQUIRE extra is not the active binding and is incomplete/corrupt or exact
        duplicate owned by this operation
      preparedCleanup = storeOperationLedger.prepareTargetRevisionCleanupOnce(
        progress,
        extra exact owner/revision/path/digest
      )
      reconcilePreparedRecoveryTargetRevisionCleanup(
        targetPlan,
        progress,
        preparedCleanup
      ) before switch
    restoreCoordinator.atomicBindingTransaction {
      REQUIRE active binding is preview exact fresh empty unbound generation and
        ordinary writes are paused for this operation
      SWITCH to verified target as local-only/unbound; quarantine prior empty store
      MARK device erase scope terminal `recoveredToLocalOnlyByExplicitChoice`, never
        DeviceEraseVerified or committed; preserve cloud scope terminal independently
      ATTACH deterministic accepted recovery receipt in this same binding transaction
        and keep quarantine artifact until a later explicit purge preview verifies
        the restored target
    }
    compositeOutcome = tryFinalizeCompositeAccountEraseOutcome(reservation)
    PUBLISH/WAKE the idempotent safe terminal projection for the device-only or
      already-terminal sibling cloud scope; a still-pending cloud sibling remains
      pending and will invoke the same finalizer later
    RETURN compositeOutcome with
      DeviceEraseRecoveryRestoredLocalOnly(exact counts/digest)
  FINALLY
    DESTROY plaintext fragments/protected temp unless atomically published
    IF action == exportProtectedRecoveryArchive AND published == false AND
      destination exists
      destination.deleteIncompletePublicationOwnedBy(exportOperation?.id)
    storeOperationLedger.releasePhaseLeaseIfOwner(
      reservation,
      deviceQuarantineRecovery
    )
END

FUNCTION authorizeBoundedDeviceEraseQuarantinePurge(
  reservationID,
  signedPreviewID,
  typedConfirmation
)
  reservation = storeOperationLedger.requireReservationSelectingScope(
    reservationID,
    thisDevice
  )
  deviceScopeState = reservation.selectedScopeState(thisDevice)
  REQUIRE deviceScopeState in [
    deviceEraseRecoveryPending,
    recoveredToLocalOnlyByExplicitChoice
  ]
  IF deviceScopeState == recoveredToLocalOnlyByExplicitChoice
    REQUIRE exact recovery receipt and immutable restored binding ID/generation/
      provenance marker (or protected later-replacement lineage) still match preview;
      do not compare mutable current content or erase later user edits. Purging cannot
      reclassify recovery as erasure
  quarantine = reservation.requireExactBoundedEncryptedRecoveryQuarantine()
  preview = erasePreviewStore.requireFreshSigned(signedPreviewID)
  REQUIRE preview binds quarantine ID/digest/bytes/created-at/purge-eligible-at,
    original erase operation/scope/counts, current recovery evidence, exact owner-
    scoped incomplete/unclaimed recovery-target cleanup set/digest (or proved none),
    and states plainly that purging ends app-retained local recovery
  REQUIRE typedConfirmation exactly matches preview and either the disclosed
    horizon has elapsed under trusted device policy or the person explicitly
    chooses purge now; elapsed time alone never silently claims erase completion
  IF deviceScopeState == deviceEraseRecoveryPending
    currentTargets = restoreCoordinator
      .inspectEveryClaimedAndUnclaimedOwnerTargetForRecoveryPlan(
        reservation.id,
        preview deterministic target-plan identity
      )
    REQUIRE no complete valid target exists and current incomplete/corrupt target
      cleanup set/digest exactly matches preview; otherwise resume recovery or issue
      a fresh signed disposition instead of purging
  storeOperationLedger.compareAndSetQuarantinePurgeAuthorized(
    reservation,
    exact quarantine revision/digest, target-cleanup set/digest, and typed
      confirmation receipt
  )
  IF deviceScopeState == recoveredToLocalOnlyByExplicitChoice
    ENQUEUE purgeRecoveredDeviceEraseQuarantineArtifact(reservation.id)
    RETURN RecoveredDeviceQuarantineArtifactPurgePending
  ENQUEUE same device cleanup job; RETURN DeviceEraseCleanupPending
END

JOB purgeRecoveredDeviceEraseQuarantineArtifact(reservationID)
  reservation = storeOperationLedger.acquirePhaseLease(
    reservationID,
    phase = recoveredDeviceQuarantineArtifactPurge
  )
  TRY
    REQUIRE reservation.selectedScopeState(thisDevice) ==
      recoveredToLocalOnlyByExplicitChoice and exact recovery receipt plus immutable
      restored binding ID/generation/provenance lineage still verify; current content
      digest is deliberately not frozen
    authorization = reservation.requireExactQuarantinePurgeAuthorization()
    completed = storeOperationLedger.fetchExactRecoveredArtifactPurgeReceipt(
      reservation,
      authorization
    )
    IF completed exists
      REQUIRE completed exactly binds artifact/key/authorization/recovery/target and
        verified absence; RETURN RecoveredDeviceQuarantineArtifactPurged(completed)
    quarantine = reservation.requireExactBoundedEncryptedRecoveryQuarantine()
    prepared = storeOperationLedger.loadRecoveredArtifactPurgeExecutionPrepared(
      reservation,
      authorization
    )
    IF prepared is absent
      before = deviceEraseQuarantineStore.inspectExactOwnerArtifactAndKey(quarantine)
      IF before is present
        verification = deviceEraseQuarantineStore.reopenAndVerifyExact(quarantine)
        REQUIRE verification exact bytes/digest/counts/key matches authorization
      ELSE
        REQUIRE authorization contains the exact signed-preview verification receipt
          for this artifact/key and current owner-scoped absence is complete; the
          person already authorized purge, so do not relabel it damage or ask again
        verification = authorizedPreviewVerificationPlusCurrentAbsence
      prepared = storeOperationLedger.persistRecoveredArtifactPurgeExecutionPrepared(
        reservation,
        authorization/quarantine/verification exact owner/path/revision/digests
      )
    current = deviceEraseQuarantineStore.inspectExactOwnerArtifactAndKey(quarantine)
    IF current is present
      REQUIRE it still exactly matches prepared
      DELETE and verify exact artifact bytes, temporary fragments, bookmark, and only
        its nonexportable quarantine key
    ELSE
      REQUIRE prepared proves the exact authorized artifact/key was verified before
        deletion and owner-scoped absence is now complete; adopt response-loss rather
        than asking for a damage acknowledgement
    storeOperationLedger.atomicRecordRecoveredArtifactPurgedOnce(
      reservation,
      authorization/quarantine/prepared/recovery/restored-target immutable provenance
        digests and exact verified-absence receipt,
      preserve device scope and overall composite state exactly; cloud sibling may
        remain pending/verified/cancelled
    )
    RETURN RecoveredDeviceQuarantineArtifactPurged(
      recovery outcome and restored data unchanged
    )
  FINALLY
    storeOperationLedger.releasePhaseLeaseIfOwner(
      reservation,
      recoveredDeviceQuarantineArtifactPurge
    )
END

FUNCTION ensureEraseCoordinatorOwnerTerminalPoll(owner, acceptedAuthorityReceipt)
  taskID = hash(
    "erase-owner-terminal-poll-v1",
    owner account-control namespace/control zone/source binding/barrier/deletion
      generation/operation ID
  )
  protectedDeviceTaskStore.upsertImmutableOrVerifySame(
    taskID,
    bindingScope = deviceGlobal(eraseCoordinatorOwnerTerminalPoll),
    ownerReference = owner protected StoreOperationReservation or takeover command,
    acceptedAuthorityReceipt exact operation/owner/token/verifier/barrier digest,
    state = runnable,
    no canonical content or private key bytes
  )
  WAKE task and RETURN taskID
END

JOB reconcileEraseCoordinatorOwnerTerminal(ownerID)
  owner = storeOperationLedger.requireCoordinatorOwnerOrSupersededState(ownerID)
  taskID = hash(
    "erase-owner-terminal-poll-v1",
    owner account-control namespace/control zone/source binding/barrier/deletion
      generation/operation ID
  )
  task = protectedDeviceTaskStore.acquireLease(taskID, exact ownerReference = ownerID)
  IF lease unavailable RETURN
  TRY
  authorityReceipt = owner.requireAuthenticatedAcceptedCoordinatorAuthorityReceipt(
    initialEraseBarrierPublication OR eraseCoordinatorTakeover
  )
  terminalPointer = privateCloudControlPlane.fetchAuthenticatedTerminalEraseOutcome(
    owner exact account-control namespace/control zone/barrier/deletion generation
  )
  IF terminalPointer is absent
    RESCHEDULE under bounded backoff/retention horizon; RETURN pending
  terminal = privateCloudControlPlane.fetchTransitionReceiptByDeterministicID(
    owner.accountControlNamespace,
    owner.controlZoneID,
    terminalPointer.deterministicTerminalOperationID
  )
  REQUIRE terminal is the exact immutable authenticated receipt named by the
    pointer and its authority chain starts at the same barrier, though a higher
    coordinator owner may have produced completion or cancellation
  reconciliationReservation = storeOperationLedger
    .createOrAdoptCloudEraseTerminalReconciliationState(
      observingOwner = owner,
      acceptedCoordinatorAuthorityReceipt = authorityReceipt,
      terminalTransitionReceipt = terminal,
      reconstruct exact protected source/barrier/AckSnapshot/disposition and
        selected-scope state; never require payload, live preview, current lease,
        old private key, or a remote-device freeze
    )
  result = reconcileAcceptedCloudEraseTerminalOutcome(
    reconciliationReservation,
    terminal,
    observerMode = owner kind
  )
  protectedDeviceTaskStore.markCompleted(taskID, digest(result))
  RETURN result
  FINALLY
    protectedDeviceTaskStore.releaseLeaseIfOwner(taskID, task.fencingToken)
END

FUNCTION renewOrAdoptEraseCoordinatorLease(
  reservation,
  purpose,
  sequence
)
  renewal = storeOperationLedger.reserveOrLoadCoordinatorRenewal(
    stable ID = hash(
      "erase-coordinator-renewal-v1",
      reservation barrier/deletion generation/current owner nonce/fencing token,
      purpose,
      sequence
    ),
    expected current lease revision and requested server expiry policy
  )
  receipt = privateCloudControlPlane.fetchCoordinatorRenewalReceipt(
    renewal.id
  )
  IF receipt exists
    REQUIRE authenticated exact owner/token/prior-next revisions/purpose/sequence
    storeOperationLedger.attachOrAdoptCoordinatorRenewal(reservation, receipt)
    IF no exact local nonexportable private key matches
      receipt.resultingLease.publicVerifier
      storeOperationLedger.markCoordinatorLeaseKeyLost(
        reservation,
        receipt.resultingLease
      )
      ensureEraseCoordinatorOwnerTerminalPoll(
        reservation,
        reservation.acceptedCoordinatorAuthorityReceipt
      )
      ENQUEUE surfaceFreshTakeoverAfterLostCoordinatorLeaseKey(reservation.id)
      RETURN coordinatorLeaseKeyLost
    RETURN receipt.resultingLease
  current = privateCloudControlPlane.fetchAuthenticatedCoordinatorLease(
    reservation barrier/deletion generation
  )
  IF current owner nonce/fencing token differs from reservation
    DELETE and verify this reservation's superseded coordinator lease private
      key; MARK supersededCoordinator and ensure the durable exact-scope owner
      terminal poll from the reservation's accepted authority receipt;
      RETURN staleCoordinator. A higher takeover token is never adopted as ours
      and its new verifier/key belongs only to the new owner
  IF current.lastAcceptedRenewalOperationKey == renewal.id
    REQUIRE its digest matches and ADOPT its authenticated lease/receipt
    IF no exact local nonexportable private key matches current.publicVerifier
      MARK coordinatorLeaseKeyLost; ensure the durable owner terminal poll;
      ENQUEUE surfaceFreshTakeoverAfterLostCoordinatorLeaseKey(reservation.id);
      RETURN coordinatorLeaseKeyLost
    RETURN current
  IF no exact local nonexportable private key matches current.publicVerifier
    storeOperationLedger.markCoordinatorLeaseKeyLost(reservation, current)
    ensureEraseCoordinatorOwnerTerminalPoll(
      reservation,
      reservation.acceptedCoordinatorAuthorityReceipt
    )
    ENQUEUE surfaceFreshTakeoverAfterLostCoordinatorLeaseKey(reservation.id)
    RETURN coordinatorLeaseKeyLost
  leaseEnvelope = canonicalCoordinatorLeaseAuthorizationEnvelope(
    current exact barrier/deletion scope/owner nonce/fencing token/revision/
      public verifier,
    renewal.id/purpose/sequence/requested expiry
  )
  leaseProof = storeOperationLedger.signWithNonexportableCoordinatorLeaseKey(
    reservation,
    digest(leaseEnvelope)
  )
  TRY
    receipt = privateCloudControlPlane.renewCoordinatorLeaseWithCAS(
      stableOperationKey = renewal.id,
      expected current owner/token/revision,
      next server expiry and immutable renewal receipt,
      transitionAuthority = coordinatorLeaseContinuationAuthority(
        current,
        leaseEnvelope/proof
      )
    )
  CATCH responseLostOrAmbiguous
    receipt = privateCloudControlPlane.fetchCoordinatorRenewalReceipt(renewal.id)
  REQUIRE receipt authenticated/exact; attach/adopt it
  IF no exact local nonexportable private key matches
    receipt.resultingLease.publicVerifier
    MARK coordinatorLeaseKeyLost; ensure the durable owner terminal poll; ENQUEUE
      surfaceFreshTakeoverAfterLostCoordinatorLeaseKey(reservation.id);
    RETURN coordinatorLeaseKeyLost
  RETURN resulting lease
  CALLER CONTRACT: `staleCoordinator` or `coordinatorLeaseKeyLost` stops the
    current query/batch/checkpoint/terminal path immediately. It may only poll an
    authenticated terminal result or enter the fresh reviewed takeover path after
    server expiry/handoff; it never falls through using an old lease variable
END

FUNCTION acquireEraseRecoverySurvivalHoldBeforeIrreversibleScope(
  reservation,
  scope
)
  recoveryConfirmation = reservation.requireCurrentCASVersionedRecoveryConfirmation()
  MATCH recoveryConfirmation.typedChoice
    protectExactRecoveryPoints:
      expected = recoveryConfirmation.exactSurvivingRecoveryPoints
      hold = recoveryPointLedger.acquireOrAdoptSurvivalHold(
        ownerOperationID = reservation.operationID,
        scope,
        exact recovery IDs/destinations/source-binding/content digests = expected,
        requiredThrough = selected-scope verified completion
      )
      IF hold does not exactly revalidate every expected receipt through
        revalidateRecoveryPoint(purpose = strictEraseRecovery) as
        losslessRestorable/available/decryptable/compatible/full-count-reconciled/
        complete-source-covering OR destination cannot guarantee immutable
        availability through completion
        storeOperationLedger.markNeedsRecoveryReconfirmation(
          reservation,
          scope,
          current safe recovery inventory,
          REQUIRE new signed preview cannot widen erase scope/counts or alter the
            existing source freeze/barrier generation
        )
        RETURN blockedBeforeIrreversibleWork
      RETURN hold bound to recoveryConfirmation revision/digest
    proceedWithoutRecovery:
      REQUIRE resolved policy permits explicit no recovery and reservation bound
        confirmation includes this exact disclosed choice even when recovery
        points existed
      RETURN explicitNoRecoveryReceipt bound to confirmation revision/digest
END

FUNCTION requireEraseRecoveryEvidenceBeforeNextDestructiveChild(
  reservation,
  scope,
  exactAcceptedProgressAndRemainingManifest
)
  confirmation = reservation.requireCurrentCASVersionedRecoveryConfirmation()
  MATCH confirmation.typedChoice
    protectExactRecoveryPoints:
      hold = reservation.requireCurrentRecoverySurvivalHold(
        scope,
        confirmation exact revision/digest/receipt set
      )
      IF hold does not currently prove every exact selected recovery point remains
        losslessRestorable, available, decryptable, compatible,
        full-count-reconciled, complete-source/content-matching, immutable, and
        retained through this scope's terminal outcome
        storeOperationLedger.markNeedsRecoveryReconfirmation(
          reservation,
          scope,
          exactAcceptedProgressAndRemainingManifest,
          REQUIRE a new signed preview preserves the original pre-erase source,
            scope, counts, barrier/generation when any, and already-deleted set
        )
        RETURN blockedRecoveryEvidence
      RETURN validProtectedRecoveryEvidence(confirmation, hold)
    proceedWithoutRecovery:
      REQUIRE resolved policy permits this choice and reservation contains the
        exact immutable typed no-recovery acknowledgement bound to confirmation
        revision, mode, recovery partition, and—after partial deletion—accepted/
        remaining counts
      REQUIRE reservation expects no recovery hold for this choice; a missing hold
        is not an error and cannot trigger a reconfirmation loop
      RETURN validExplicitNoRecoveryEvidence(confirmation)
END

FUNCTION previewChangedEraseRecovery(reservationID, affectedScope)
  reservation = storeOperationLedger.requireState(
    reservationID,
    needsRecoveryReconfirmation
  )
  mode =
    IF no irreversible-work receipt exists for affectedScope
    THEN beforeIrreversibleWork
    ELSE postPartialDeletion
  candidates = recoveryPointLedger.currentSurvivingRecoveryOptionsForAccount(
    reservation.accountNamespace,
    requireCapability = losslessRestorable,
    requireCurrentStatus = [available, decryptable, compatible, fullCountReconciled],
    requireCompleteOriginalSourceCoverage = true,
    purpose = strictEraseRecovery
  )
  IF mode == postPartialDeletion
    REQUIRE exact accepted child/batch/deleted-set receipts and remaining manifest
      are immutable and, for cloud scope, current coordinator lease is
      authenticated/owned
    FILTER candidates to recovery points whose verified source snapshot/content
      digest covers the complete original pre-erase frozen inventory; a backup
      created from the already-partial source is ineligible
    IF no complete pre-erase point exists AND resolved policy requires recovery
      RETURN EraseRecoveryArchitectureBlockedAfterPartialDeletion(
        exact completed/remaining counts; never continue destructively
      )
    IF resolved policy permits explicit no recovery
      INCLUDE a separately typed proceed-without-recovery-after-partial choice
        naming exact completed/remaining counts
  ELSE
    IF resolved policy requires protected recovery and no selectable surviving
      point exists
      RETURN EraseRecoveryRequiredBeforeDeletion(no destructive child accepted)
    IF resolved policy permits proceeding without protected recovery
      INCLUDE exactly one accurate typed choice for the current partition:
        no recovery point survives before deletion
        | surviving points exist but none will be protected before deletion
  preview = signOperationalPreview(
    reservation ID/revision and current recovery-confirmation revision/digest,
    exact existing source freeze, scope, account/store/cloud/deletion generation,
      barrier when any, and original deletion counts,
    mode plus accepted child/batch/deleted-set and remaining-manifest digests,
      current coordinator token/revision when cloud scope,
    current exact strict-lossless surviving/erased recovery partition and
      candidates' available/decryptable/compatible/full-count receipts,
    required typed phrase/acknowledgements,
    no scope/count/source-inventory widening,
    issuedAt, expiresAt
  )
  erasePreviewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION reconfirmChangedEraseRecovery(
  reservationID,
  signedRecoveryPreviewID,
  affectedScope,
  typedConfirmation,
  acknowledgements
)
  reservation = storeOperationLedger.acquirePhaseLease(
    reservationID,
    phase = recoveryReconfirmation
  )
  TRY
    REQUIRE reservation state == needsRecoveryReconfirmation
    preview = erasePreviewStore.requireExactReservationPreview(
      signedRecoveryPreviewID,
      reservationID
    )
    REQUIRE preview binds the existing source freeze, scope, account/store/cloud/
      deletion generation, barrier when any, original counts, and prior recovery
      confirmation revision/digest; it may update only exact surviving recovery receipts and cannot
      widen scope or recapture mutable source inventory
    REQUIRE preview.affectedScope == affectedScope and affectedScope was selected
      by the original frozen erase command
    IF preview.mode == postPartialDeletion
      REQUIRE accepted child/batch/deleted-set receipts, remaining manifest, and
        current coordinator lease/token/revision still exactly match; selected
        recovery point proves complete original pre-erase frozen snapshot digest
    REQUIRE typedConfirmation and acknowledgements exactly satisfy the resolved
      recovery policy for preview's new partition
    REQUIRE recoveryPointLedger.revalidateAllExact(
      preview.survivingReceipts,
      using = revalidateRecoveryPoint(purpose = strictEraseRecovery),
      requireCapability = losslessRestorable,
      requireCurrentStatus = [available, decryptable, compatible, fullCountReconciled]
    ) matches every ID/destination/source/content/full-coverage digest
    selectedRecoveryChoiceAndEvidence =
      IF preview selects complete pre-erase recovery point(s)
      THEN
        newHold = recoveryPointLedger.acquireOrAdoptSurvivalHold(
          reservation.operationID,
          preview selected complete recovery receipts,
          requiredThrough = affectedScope terminal outcome
        )
        REQUIRE newHold exact and durable before replacing prior confirmation
        typedChoice = protectExactRecoveryPoints(preview selected exact receipts),
        evidence = newHold
      ELSE
        REQUIRE resolved policy permits proceeding without protected recovery
        IF preview.mode == postPartialDeletion
          REQUIRE typed confirmation explicitly chooses proceed without recovery
            after partial deletion and names exact completed/remaining counts
        ELSE
          REQUIRE typed confirmation accurately chooses either no recovery point
            survives before deletion OR available points will deliberately remain
            unprotected before deletion, matching preview's partition
        typedChoice = proceedWithoutRecovery,
        evidence = immutable mode/partition/count-bound no-recovery acknowledgement
    storeOperationLedger.compareAndSetUpdatedRecoveryConfirmation(
      reservation,
      expectedPriorRevisionAndDigest = preview.priorRecoveryConfirmation,
      preview exact safe recovery partition,
      nextRevision,
      digest(typedConfirmation, acknowledgements),
      selectedRecoveryChoiceAndEvidence,
      preserve accepted deletion receipts and remaining manifest unchanged
    )
    MARK affectedScope cleanup phase runnable against the same frozen operation;
      before-irreversible mode will acquire the hold at its first destructive
      child, while post-partial mode atomically replaces the prior invalid hold
      and resumes only the immutable remaining manifest
    RETURN erasePendingReceipt(reservation)
  FINALLY
    storeOperationLedger.releasePhaseLeaseIfOwner(
      reservation,
      recoveryReconfirmation
    )
END

FUNCTION previewChangedEraseControlRegistration(reservationID)
  reservation = storeOperationLedger.requireState(
    reservationID,
    needsControlRegistrationReconfirmation
  )
  REQUIRE no erase-barrier transition receipt and no payload deletion exists
  history = privateCloudControlPlane.fetchAuthenticatedInstallationRegistrationHistory(
    reservation account-control namespace,
    deviceState.stableInstallationControlID
  )
  preview = signOperationalPreview(
    reservation ID/revision, exact frozen source/scope/counts/recovery/cloud/
      deletion generation,
    prior and current authenticated complete registration history/operation
      receipt digests,
    allowed exact adoption/re-registration/retirement reconciliation choices
      under current open account epoch,
    issuedAt, expiresAt
  )
  erasePreviewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION reconfirmChangedEraseControlRegistration(
  reservationID,
  signedControlPreviewID,
  confirmation
)
  reservation = storeOperationLedger.acquirePhaseLease(
    reservationID,
    phase = controlRegistrationReconfirmation
  )
  TRY
    REQUIRE no erase-barrier transition receipt and no payload deletion exists
    preview = erasePreviewStore.requireExactReservationPreview(
      signedControlPreviewID,
      reservationID
    )
    REQUIRE preview binds the existing frozen source/scope/counts/recovery/
      cloud/deletion generation and exact authenticated registration-operation
      history; only the control-origin tuple/disposition may change
    REQUIRE confirmation explicitly adopts the exact accepted rotation/
      retirement OR completes reviewed re-registration while account epoch is
      still open
    REQUIRE current authenticated registration history exactly matches preview
    storeOperationLedger.atomicReplacePreservedEraseControlOriginAndFence(
      reservation,
      exact active snapshot-candidate tuple/key reservation OR exact
        prepublication retirement/not-required receipt,
      complete authenticated installation history/exactOwnedSet and receipt
        digest from preview,
      release old local registration-operation fence only after new fence owns
        the operation
    )
    MARK cloud deletion runnable with the same immutable data plan
    RETURN erasePendingReceipt(reservation)
  FINALLY
    storeOperationLedger.releasePhaseLeaseIfOwner(
      reservation,
      controlRegistrationReconfirmation
    )
END

FUNCTION previewPublishedEraseSnapshotDisposition(reservationID)
  reservation = storeOperationLedger.requireState(
    reservationID,
    needsPublishedSnapshotDispositionResolution
  )
  REQUIRE exact published barrier/transition receipt and immutable AckSnapshot
  history = privateCloudControlPlane
    .fetchAuthenticatedInstallationRegistrationHistory(
      reservation account-control namespace,
      deviceState.stableInstallationControlID
    )
  ownedRequired = reservation.ackSnapshot.required set intersect history.owned set
  REQUIRE ownedRequired is nonempty and every generation has preserved local key/
    activation operation evidence or an authenticated exact retirement receipt
  preview = signOperationalPreview(
    reservation ID/revision,
    exact barrier/AckSnapshot account/zone/binding/policy/digest/fence,
    every owned required ID/generation/verifier and preserved key-reservation/
      activation/rotation/retirement evidence digest,
    allowed choice per generation =
      IF active with preserved key THEN deliverAckWithItsPreservedKey
      ELSE attachAuthenticatedRetirementDisposition,
    no re-registration/current-generation substitution,
    issuedAt, expiresAt
  )
  erasePreviewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION resolvePublishedEraseSnapshotDisposition(
  reservationID,
  signedDispositionPreviewID,
  confirmation
)
  reservation = storeOperationLedger.acquirePhaseLease(
    reservationID,
    phase = publishedSnapshotDisposition
  )
  TRY
    REQUIRE exact erase barrier/transition receipt and immutable AckSnapshot
      already exist; source remains frozen and no registration is promoted,
      substituted, or rebound after the barrier
    preview = erasePreviewStore.requireExactReservationPreview(
      signedDispositionPreviewID,
      reservationID
    )
    REQUIRE preview binds every snapshotted generation owned by this installation,
      each preserved key/activation/rotation/retirement receipt, barrier scope/
      fence/digest, and current server disposition
    REQUIRE confirmation chooses only, per exact required generation:
      deliverAckWithItsPreservedKey | attachAuthenticatedRetirementDisposition
    TRANSACTION
      REQUIRE AckSnapshot and local protected evidence still exactly match
      FOR required generation
        IF preserved key is valid and generation active at publication/currently
          CREATE exact scoped ACK intent and independent delivery task
        ELSE
          REQUIRE exact effective retirement plus target-specific accepted-write
            disposition; attach it without signing as another generation
      MARK published snapshot disposition runnable when every owned requirement
        has one deterministic ACK-or-retirement path
    COMMIT
    WAKE ACK tasks and RETURN erasePendingReceipt(reservation)
  FINALLY
    storeOperationLedger.releasePhaseLeaseIfOwner(
      reservation,
      publishedSnapshotDisposition
    )
END

FUNCTION reconcileLocalRegistrationLineageFromEraseTerminal(
  accountControlNamespace,
  acceptedTerminal,
  localDispositionEvidence
)
  history = privateCloudControlPlane.fetchAuthenticatedInstallationRegistrationHistory(
    accountControlNamespace,
    deviceState.stableInstallationControlID
  )
  REQUIRE history is complete through acceptedTerminal.serverFence and acceptedTerminal
    exactly binds its AckSnapshot plus retirement/disposition mutations
  targetRelatedTuples = deduplicatedUnionByExactRegistrationTuple(
    history.everyAuthenticatedLocallyOwnedTupleRelevantAtOrBeforePublicationForExactTarget(
      acceptedTerminal exact account/store/cloud/deletion scope,
      acceptedTerminal.barrierPublicationFence,
      include required-at-publication, never-active, and prepublication-retired tuples
    ),
    deviceState/protectedRegistrationOperationLedger
      .locallyOwnedPendingOrPrepublicationRetiredTuplesForExactTarget(
        acceptedTerminal exact account/store/cloud/deletion scope,
        created or frozen no later than acceptedTerminal.barrierPublicationFence
      )
  )
  REQUIRE the server-derived arm is complete and each of its tuples classifies as
    requiredAtPublication, neverActiveThroughPublication, or exactRetirementEffective
    BeforePublication; local row absence cannot remove a server-history tuple
  REQUIRE targetRelatedTuples excludes every unrelated post-barrier registration
    generation; a later reviewed join is neither retired nor cleaned by this erase
  FOR tuple IN targetRelatedTuples
    IF history proves tuple was never server-active through publication
      REQUIRE localDispositionEvidence has exact not-required-never-active proof
      deviceState.persistTerminalNotRequiredDisposition(tuple, proof)
    ELSE IF history has exact effective retirement before
      acceptedTerminal.barrierPublicationFence
      prepublicationRetirement = history.exactRetirementReceipt(tuple)
      REQUIRE localDispositionEvidence has the exact authenticated
        notRequiredPrePublicationRetirement proof and fence ordering
      deviceState.reconcileExistingExactRetirementReceiptWithoutClaimingTerminal(
        tuple,
        prepublicationRetirement,
        localDispositionEvidence,
        never require or claim an acceptedTerminal retirement mutation
      )
    ELSE
      IF local tuple is pendingLocal AND history has an accepted activation receipt
        deviceState.adoptExactActivationReceiptWithoutChangingGeneration(history)
      retirement = acceptedTerminal.requireExactTerminalRetirementReceipt(tuple)
      REQUIRE retirement authenticated, effective at the terminal fence, and
        chains from this tuple's immutable verifier plus AckSnapshot policy
      deviceState.atomicAdoptExactTerminalRetirement(
        tuple,
        retirement,
        reject a different current account/generation and never create/reuse one
      )
    DELETE and verify only this tuple's local control proof/private-key handle
      after DeviceState durably says never-active/not-required or retired by the
      exact authenticated prepublication-or-terminal receipt/disposition selected
      above
  IF targetRelatedTuples has no locally materialized DeviceState tuple
    REQUIRE the complete nonempty-or-proved-empty server-derived set was included and,
      for every target-related generation, history proves never active through
      publication, OR exact retirement effective before publication plus its
      authenticated not-required disposition, OR exact acceptedTerminal retirement
      for a generation active/required at publication. Persist this fence-ordered
      retired lineage plus complete server-derived-set digest so reviewed
      re-registration cannot reuse it
  orphanHandles = protectedRegistrationOperationLedger
    .enumerateEveryExactOrphanKeyReservationForTargetRelatedTuples(
      accountControlNamespace,
      targetRelatedTuples,
      acceptedTerminal exact target/publication fence,
      exclude only exact current handles already deleted-and-verified above;
        include abandoned activation/rotation verifier plans even when the same
        tuple still has a DeviceState row
    )
  FOR handle IN deduplicateByExactKeyReservationID(orphanHandles)
    REQUIRE authenticated history plus local operation evidence proves its exact
      tuple is never-active/not-required, prepublication-retired with exact
      disposition, or terminally retired
    DELETE and verify that exact orphan handle; never delete a later/unrelated key
  RETURN immutable localTerminalRegistrationReconciliationReceipt(
    acceptedTerminal operation/fence/AckSnapshot and every local disposition/
      retirement/key-cleanup digest
  )
END

FUNCTION tryFinalizeCompositeAccountEraseOutcome(reservation)
  deviceState = reservation.selectedScopeState(thisDevice)
  cloudState = reservation.selectedScopeState(privateICloud)
  MATCH reservation.selectedScopes
    [thisDevice]:
      IF deviceState == verified
        REQUIRE zero registration/coordinator key handles for this operation
        MARK committed with exact DeviceEraseVerified receipt
      ELSE IF deviceState == recoveredToLocalOnlyByExplicitChoice
        MARK terminal deviceEraseReversedByRecovery with exact recovery receipt;
          never committed or DeviceEraseVerified
      ELSE RETURN pending
    [privateICloud]:
      IF cloudState == verified
        REQUIRE zero coordinator/registration key handles
        MARK committed with PrivateCloudEraseVerified receipt
      ELSE IF cloudState == cancelledByTakeoverToLocalOnly
        MARK terminal cancelledToLocalOnly(cloudPayloadRetained = true), never
          committed/eraseVerified
      ELSE RETURN pending
    [thisDevice, privateICloud]:
      IF cloudState == verified AND deviceState == verified
        REQUIRE zero registration/coordinator key handles
        MARK committed with composite bothScopesVerified receipt
      ELSE IF cloudState == cancelledByTakeoverToLocalOnly
        IF deviceState not in [verified, recoveredToLocalOnlyByExplicitChoice]
          RETURN pendingDeviceEraseCloudRetained  // preserve device freeze/hold
        REQUIRE zero registration/coordinator key handles
        IF deviceState == verified
          MARK terminal deviceErasedCloudRetained with exact device verification,
            zero-batch cloud cancel/retained-payload receipts; never committed or
            eraseVerified for the combined command
        ELSE
          MARK terminal deviceAndCloudRetainedAfterRecoveryAndCancel with exact
            recovery/zero-batch-cancel receipts; never committed/eraseVerified
      ELSE IF deviceState == recoveredToLocalOnlyByExplicitChoice AND
        cloudState == verified
        REQUIRE zero registration/coordinator key handles
        MARK terminal cloudErasedDeviceRecoveredLocalOnly with exact cloud
          verification and device recovery receipts; never claim both-scopes erase
      ELSE RETURN pending
  RELEASE survival holds/temporary targets only under their artifact-specific exact
    receipts and preserve everything needed by a pending sibling scope. If the
    device selected-scope state is recoveredToLocalOnlyByExplicitChoice, preserve
    the exact retained bounded quarantine artifact plus nonexportable key regardless
    of overall terminal state; only its explicit purge or truthful damage/absence
    disposition may release it. Scope terminality alone is never cleanup authority
  RETURN reservation.exactCompositeTerminalOrPendingOutcome
END

FUNCTION reconcileAcceptedCloudEraseTerminalOutcome(
  reservation,
  acceptedTerminal,
  observerMode // initiatingErase | takeover; never used as terminal authority
)
  // This is the single response-loss and ordinary-success reconciliation path.
  // The authenticated server receipt is the authority; current registration,
  // lease ownership, payload presence, and possession of an old proof key may
  // all have changed after its acceptance fence.
  REQUIRE acceptedTerminal is the authenticated receipt returned by the atomic
    transition or fetched by deterministic operation ID before any current-state
    gate, and exactly binds reservation account/control zone/source
    store/cloud/deletion generation, barrier digest, AckSnapshot, terminal kind,
    mutation digest, and accepted server fence
  MATCH acceptedTerminal.kind
    eraseVerified:
      REQUIRE receipt proves exact empty-inventory evidence, independent retention
        gate, and retirement/disposition of every required snapshot generation
      terminalReceipt = deterministic PrivateCloudEraseVerified from the accepted
        transition fields and exact deleted counts
    eraseCancelledToLocalOnly:
      REQUIRE acceptedTerminal's authenticated authority/receipt chain proves the
        terminal producer was an accepted coordinator takeover followed by its
        lease-authorized cancel transition, regardless of which old owner now
        observes it; also require zero accepted deletion batches, retained
        quarantined cloud payload, exact signed cancel choice, and retirement/
        disposition of every required snapshot generation
      terminalReceipt = deterministic CloudEraseCancelledToLocalOnly(
        cloudPayloadRetained = true
      )
  localRegistrationTerminalReceipt =
    reconcileLocalRegistrationLineageFromEraseTerminal(
      reservation.accountControlNamespace,
      acceptedTerminal,
      reservation.localAckRetirementOrNotRequiredEvidence
    )
  storeOperationLedger.atomicAdoptCloudEraseTerminalOnce {
    ATTACH immutable acceptedTerminal, terminalReceipt, and exact local terminal-
      registration reconciliation receipt by digest
    storeCoordinator.retireOnlyExactCloudBindingOrMatchingRemoteFreeze {
      quarantine/cancel prior-generation outbox, pull, ACK, token, and sync tasks
      clear old cloud hydration state and cloud-derived projections
      IF reservation selected thisDevice
        MATCH reservation.selectedScopeState(thisDevice)
          requested | cleanupPending | deviceEraseRecoveryPending:
            retire/unbind only the old cloud generation while preserving the exact
              device-reset read-only/cleanup state; do not admit canonical writes
          recoveredToLocalOnlyByExplicitChoice:
            REQUIRE exact recovery receipt plus active recovered binding/generation/
              provenance or protected later-replacement lineage
            retire only the old cloud generation/tasks; preserve the recovered
              local-only binding, all later user edits, and writable readiness
          verified:
            REQUIRE exact verified fresh local-only binding or protected later-
              replacement lineage; preserve its writable local state
      ELSE IF canonical local data remains
        unbind it and make it writable local-only
      require a reviewed fresh cloud generation before any later synchronization
    }
    IF acceptedTerminal.kind == eraseVerified
      MARK this cloud scope verified
    ELSE
      IF reservation is the terminal-producing takeover command
        MARK it cancelledToLocalOnly, never eraseVerified
      ELSE
        MARK observing account-erase cloud phase
          cancelledByTakeoverToLocalOnly, preserve any selected device phase,
          and never mutate/create a local takeover command
    MARK accepted terminal transition locally reconciled
  }
  RELEASE only the privateICloud-scope recovery survival hold after that atomic
    adoption. Preserve a distinct thisDevice-scope hold/frozen manifest while its
    scope is requested/cleanupPending/recoveryPending; exact device verification or
    explicit recovered-to-local-only receipt releases that hold under its own rules,
    while retained quarantine artifact/key follows its separate purge/damage policy.
    Cancellation has no deleted cloud payload but may still release a cloud-scope
    hold reserved before the cancel transition
  REQUIRE localRegistrationTerminalReceipt proves every locally owned
    snapshotted generation is durably retired/not-required before its key deletion
  storeOperationLedger.deleteAndVerifyCoordinatorLeaseKeyAfterTerminalOutcome(
    reservation,
    acceptedTerminal
  )
  REQUIRE no operation-owned coordinator lease key remains
  compositeOutcome = tryFinalizeCompositeAccountEraseOutcome(reservation)
  PUBLISH only the safe idempotent terminal projection to the active fresh/local
    store; failure leaves a retryable projection job and never redoes cloud work
  RETURN compositeOutcome with terminalReceipt
END

JOB continuePrivateCloudErase(reservationID)
  reservation = storeOperationLedger.acquirePhaseLease(
    reservationID,
    phase = cloudDeletionPhase
  )
  TRY
  completionOperationID = deterministicChildOperationID(
    reservation.operationID,
    "erase-verified",
    reservation.cloudDeletionControlPlan.deletionGeneration
  )
  acceptedCompletion = privateCloudControlPlane.fetchAcceptedTransitionForOwner(
    completionOperationID,
    kind = eraseVerified
  )
  IF acceptedCompletion exists
    REQUIRE authenticated exact reservation/barrier/deletion/snapshot/empty-
      inventory/retirement binding
    RETURN reconcileAcceptedCloudEraseTerminalOutcome(
      reservation,
      acceptedCompletion,
      observerMode = initiatingErase
    )
  REQUIRE reservation.cloudDeletionState == active
  REQUIRE immutable control plan, adopted source freeze, and safe account binding
    still validate
  freezeReceipt = reservation.adoptedSourceFreeze
  // Private CloudKit deletion uses current system account authentication, not
  // an app-owned bearer/Keychain secret. If system authentication disappears,
  // remain cleanupPending and wait; never claim or infer completion.
  REQUIRE cloudAccountProvider.currentAccount safely matches control-plan account
  REQUIRE resolved DEC-ERASE-BARRIER-001 implementation provides an enforceable
    deletion-generation fence before deleting any payload zone
  deletionGeneration = reservation.cloudDeletionControlPlan.deletionGeneration
  REQUIRE deletionGeneration == reservation.signedFrozenPreview.nextGeneration
    AND freezeReceipt.canonicalRequestReceipt.deletionGeneration
  IF reservation.eraseBarrierTransitionSpec is absent
    initialLeaseKey = storeOperationLedger.reserveOrAdoptCoordinatorLeaseKey(
      reservation,
      generation = 1,
      keyPlanRevision = 1,
      generate nonexportable private key and nonsecret unidentifying verifier;
        key is control-only and retained until verified/cancel/takeover loss
    )
    currentAccountEpoch = privateCloudControlPlane
      .fetchAuthenticatedAccountControlEpoch(
        reservation.cloudDeletionControlPlan.accountControlNamespace
      )
    REQUIRE currentAccountEpoch.state == open; a prior erase/terminal control
      state requires explicit adoption/replan, never overwrite
    storeOperationLedger.attachEraseBarrierTransitionSpecIfAbsent(
      reservation,
      expectedEpoch/revision = currentAccountEpoch,
      nextEpoch = eraseBarrier(
        deletionGeneration,
        barrierDigest = digest(
          deletionGeneration,
          reservation.cloudDeletionControlPlan.randomControlNonce,
          reservation.cloudDeletionControlPlan.protocolVersion
        )
      ),
      mutation = atomically create minimal noncontent erase barrier and initial
        server coordinator lease containing random frozen deletion generation,
        operation-bound control nonce, protocol version, trusted deleted-at/
        retention horizon, random owner nonce, monotonic fencing token 1, server
        expiry/renewal policy, initialLeaseKey.publicVerifier, and no preview/
        content/device-name/personal data,
      localOnlyAuthorizationAttachment =
        newCoordinatorLeaseKeyHandle = initialLeaseKey.opaqueHandle excluded from
          server mutation/receipt payload but required for establishment proof
    )
  ELSE
    // The persisted verifier-bearing spec is immutable until a complete receipt
    // query proves it unaccepted. Never reserve, generate, or replace a key here.
    initialLeaseKey = storeOperationLedger.loadExactCoordinatorLeaseKeyForSpec(
      reservation.eraseBarrierTransitionSpec
    )  // may be unavailable; performControlEpochTransition remains receipt-first
  TRY
    eraseBarrierTransition = performControlEpochTransition(
      spec = reservation.eraseBarrierTransitionSpec plus exact
        account-control namespace/control zone/source store/cloud/deletion scope,
      ownerOperationID = deterministicChildOperationID(
        reservation.operationID,
        "erase-barrier",
        reservation.eraseBarrierTransitionSpec.expectedEpochRevision
      )
    )
  CATCH controlEpochCompareAndSetConflictBeforeAcceptance
    REQUIRE no exact transition receipt exists for the reserved operation key
    storeOperationLedger.replanEraseBarrierExpectedOpenEpochFromAuthenticatedState(
      reservation,
      preserve same deletion generation, barrier payload/digest, and frozen
        inventory; allocate a new fenced attempt key
    )
    RETURN cleanupPending  // retry; no payload was deleted
  CATCH originRegistryRevisionOrGenerationChangedBeforeAcceptance
    REQUIRE no exact erase-barrier transition receipt exists
    history = privateCloudControlPlane.fetchAuthenticatedInstallationRegistrationHistory(
      reservation.cloudDeletionControlPlan.accountControlNamespace,
      deviceState.stableInstallationControlID
    )
    storeOperationLedger.markNeedsControlRegistrationReconfirmation(
      reservation,
      exact accepted activation/rotation/retirement history,
      REQUIRE updated signed preview preserves frozen source/scope/counts/
        deletion generation and performs no payload deletion
    )
    RETURN cleanupPending
  CATCH deviceControlKeyUnavailableBeforeAcceptance
    REQUIRE no exact erase-barrier transition receipt exists and no payload-deletion
      batch has been accepted; the frozen source and immutable cloud plan remain
      unchanged
    history = privateCloudControlPlane.fetchAuthenticatedInstallationRegistrationHistory(
      reservation.cloudDeletionControlPlan.accountControlNamespace,
      deviceState.stableInstallationControlID
    )
    storeOperationLedger.markNeedsControlRegistrationReconfirmation(
      reservation,
      reason = preserved active control origin lost its exact private key after
        source freeze but before barrier acceptance,
      history plus exact missing-key/activation/rotation evidence,
      allowed path = reviewed retirement/re-registration under open account epoch;
        typed resolved person/system recovery may authorize retirement of the lost-
        key generation, but initial barrier publication still resumes only after a
        reviewed fresh active registration/key owns the control-origin fence,
      prohibit reopening source writes, changing erase scope/inventory/generation,
        or retrying signatures with a same-generation replacement key
    )
    RETURN cleanupPending
  CATCH leaseEstablishmentKeyUnavailableBeforeAcceptance
    REQUIRE no exact transition receipt exists for the reserved operation key
    storeOperationLedger.abandonUnacceptedCoordinatorKeyAndReplanBarrierAttempt(
      reservation,
      allocate a new nonexportable key/public verifier, replace only the local
        establishment attachment and verifier-bearing mutation, and allocate a
        new deterministic transition attempt; preserve deletion generation,
        barrier semantics, frozen source, inventory, and confirmation unchanged
    )
    RETURN cleanupPending  // no barrier/owner was published
  publication = eraseBarrierTransition.requireExactPublishedBarrierRecord()
  acceptedLeaseKey = storeOperationLedger.loadExactCoordinatorLeaseKeyMatching(
    publication.publicVerifier,
    reservation.eraseBarrierTransitionSpec
  )
  IF acceptedLeaseKey has no usable private key matching publication.publicVerifier
    storeOperationLedger.markCoordinatorLeaseKeyLost(reservation, publication)
    ensureEraseCoordinatorOwnerTerminalPoll(
      reservation,
      eraseBarrierTransition.authenticatedServerReceipt
    )
    ENQUEUE surfaceFreshTakeoverAfterLostCoordinatorLeaseKey(reservation.id)
    RETURN cleanupPending
  coordinatorLease = storeOperationLedger
    .attachOrAdoptInitialCoordinatorLeaseFromBarrierReceipt(
      reservation,
      publication.exactOwnerNonce/FencingToken/serverExpiry/recordRevision/
        publicVerifier,
      privateKeyHandle = acceptedLeaseKey.opaqueHandle
    )
  ensureEraseCoordinatorOwnerTerminalPoll(
    reservation,
    eraseBarrierTransition.authenticatedServerReceipt
  )
  coordinatorLease = renewOrAdoptEraseCoordinatorLease(
    reservation,
    purpose = initialContinuation,
    sequence = reservation.nextLeaseRenewalSequence
  )
  IF coordinatorLease in [staleCoordinator, coordinatorLeaseKeyLost]
    RETURN cleanupPending
  storeOperationLedger.attachRenewedCoordinatorLease(reservation, coordinatorLease)
  REQUIRE every subsequent inventory query, reconfirmation, deletion batch,
    checkpoint, completion, cancel, or renewal presents this exact current server
    fencing token; losing it makes this worker stale immediately
  ackSnapshot = requiredAckSnapshot(
    accountControlNamespace = reservation.cloudDeletionControlPlan
      .accountControlNamespace,
    controlZoneID = publication.controlZoneID,
    targetBindingScope = reservation.cloudDeletionControlPlan
      .exactSourceStoreCloudAndDeletionGenerationScope,
    eraseBarrier,
    publication.barrierDigest,
    publication.serverFence,
    reservation.cloudDeletionControlPlan.registryPolicyVersion
  )
  storeOperationLedger.attachAckSnapshotIfAbsent(reservation, ackSnapshot)
  initiatorServerHistory = privateCloudControlPlane
    .fetchAuthenticatedInstallationRegistrationHistory(
      reservation.cloudDeletionControlPlan.accountControlNamespace,
      deviceState.stableInstallationControlID,
      complete through publication.serverFence
    )
  initiatorTargetTuples = deduplicatedUnionByExactRegistrationTuple(
    initiatorServerHistory.generationsRelevantAtOrBeforeBarrierPublicationForExactTarget(
      reservation.cloudDeletionControlPlan.exactSourceStoreCloudAndDeletionGenerationScope,
      publication.serverFence
    ),
    freezeReceipt.preservedInstallationRegistrationHistory
      .pendingOrPrepublicationRetiredTuplesForExactTarget(
        reservation.cloudDeletionControlPlan.exactSourceStoreCloudAndDeletionGenerationScope,
        publication.serverFence
      )
  )
  initiatorDispositions = []
  IF initiatorTargetTuples is empty
    REQUIRE initiatorServerHistory has complete authenticated empty-owned-history proof
    initiatorDispositions += authenticatedNoRegistrationEverActive(proof)
  FOR tuple IN initiatorTargetTuples
    IF ackSnapshot requires tuple
      existing = privateCloudControlPlane.fetchExactAckOrRetirementDisposition(
        tuple,
        ackSnapshot exact target
      )
      IF existing is valid
        initiatorDispositions += existing
      ELSE IF initiatorServerHistory has exact retirement effective after publication
        initiatorDispositions += retirementDispositionForTarget(
          ackSnapshot,
          tuple,
          initiatorServerHistory.exactRetirementReceipt
        )
      ELSE
        preserved = freezeReceipt.preservedInstallationRegistrationHistory
          .findExactTupleAndKey(tuple)
        IF preserved has exact usable key and source-freeze old-work disposition
          initiatorDispositions += requiredAckDispositionNeedsDelivery(tuple, preserved)
        ELSE
          initiatorDispositions += blockedRequiredDispositionNeedsRecovery(
            tuple,
            exact activation/retirement/key evidence; never substitute a different
              generation or call it not-required
          )
    ELSE IF initiatorServerHistory proves tuple never server-active through publication
      initiatorDispositions += notRequiredNeverActive(tuple, exact proof)
    ELSE IF initiatorServerHistory has exact retirement effective before publication
      initiatorDispositions += notRequiredPrePublicationRetirement(
        tuple,
        exact receipt/fence ordering
      )
    ELSE
      FAIL closed; every generation active at publication must be snapshot-required,
        and local-row absence cannot downgrade it
  TRANSACTION in protected coordinator, not frozen canonical source
    REQUIRE exact AckSnapshot, source freeze, tuple-set digest, and current operation
      fencing token still match
    FOR disposition IN initiatorDispositions
      IF disposition == requiredAckDispositionNeedsDelivery
        CREATE exact scoped ACK intent plus independent deterministic delivery task
      ELSE IF disposition == blockedRequiredDispositionNeedsRecovery
        PERSIST exact blocked-generation evidence plus reviewed recovery task and mark
          published-snapshot disposition resolution pending
      ELSE
        PERSIST exact authenticated ACK/retirement/not-required disposition
    PERSIST complete initiator target-tuple/disposition-set digest
  COMMIT
  WAKE ACK/recovery tasks independently and ATTEMPT bounded ACK delivery now
  IF initiatorDispositions contains blockedRequiredDispositionNeedsRecovery
    RETURN cleanupPending; resolution state and terminal poll remain durable
  REQUIRE exactAckSnapshotSatisfied(reservation.ackSnapshot)
  REQUIRE resolved erase-barrier safety/retention gate is independently
    satisfied; an ACK never substitutes for retention and time never implies ACK
  REQUIRE every cloud writer/outbox request is generation-bound; old-generation
    writes are rejected or isolated in retired zones and are repeatedly removed

  safeAccountBinding = reservation.cloudDeletionControlPlan.safeAccountBinding
  confirmedFullInventory = reservation.confirmedCloudInventorySnapshot
    OR reservation.signedFrozenPreview.cloudKnownInventorySnapshot
  serverBatchProgress = privateCloudControlPlane
    .fetchAuthenticatedDeterministicEraseBatchAndCheckpointReceipts(
      reservation exact account/control zone/barrier/deletion generation,
      expected deterministic batch-ID/payload derivation from confirmedFullInventory,
      coordinator owner/token chain through current lease
    )
  REQUIRE every receipt has exact immutable batch payload/scope/digest/token chain;
    atomically adopt any response-lost accepted receipt/checkpoint before comparing
    payload inventory or choosing remaining work
  storeOperationLedger.adoptEraseBatchProgressOnce(
    reservation,
    serverBatchProgress
  )
  authoritativeRemainingInventory = cloudAdapter.completeInventoryAfterBarrier(
    safeAccountBinding,
    publication.serverFence,
    expectedCoordinatorFencingToken = coordinatorLease.fencingToken,
    includeAppOwnedCloudDocumentsAndBackups = true
  )
  REQUIRE inventory query is complete, authenticated, and stable after every
    required ACK/effective retirement
  reconciledFullInventory = disjointUnion(
    authoritativeRemainingInventory,
    serverBatchProgress.exactAcceptedDeletedSetEvidence
  )
  IF reconciledFullInventory scope/stable IDs/revisions/count/digest differs from
    confirmedFullInventory OR accepted deleted and remaining sets overlap
    updatedPreview = signOperationalPreview(
      same scope/reservation/freeze/barrier,
      exact accepted batch/deleted-set receipts and authoritative remaining IDs/
        revisions/counts/dependency digest,
      required typed reconfirmation,
      truthful mode =
        IF accepted deleted set is empty THEN beforeIrreversibleWork
        ELSE postPartialDeletion,
      never state that no payload deletion occurred when receipts prove otherwise
    )
    storeOperationLedger.markNeedsCloudInventoryReconfirmation(
      reservation,
      updatedPreview
    )
    RETURN EraseNeedsReconfirmation(updatedPreview)
  IF reservation.cloudDeletionManifest is absent
    manifest = planPrivateCloudDeletionBatchesFromAuthoritativeInventory(
      confirmedFullInventory,
      deletionGeneration,
      publication.barrierDigest
    )
    REQUIRE every adopted server receipt maps to exactly one derived batch
    storeOperationLedger.attachImmutableDeletionManifest(reservation, manifest)
  REQUIRE reservation.cloudDeletionManifest exactly covers confirmedFullInventory;
    its remainingBatches are derived only by subtracting exact adopted accepted
    batch receipts, never by shrinking/replanning the manifest from current cloud
  IF reservation has no cloudIrreversibleWorkStartedReceipt
    recoveryHold = acquireEraseRecoverySurvivalHoldBeforeIrreversibleScope(
      reservation,
      privateICloud
    )
    IF recoveryHold == blockedBeforeIrreversibleWork RETURN cleanupPending
    storeOperationLedger.attachCloudIrreversibleWorkStartedReceipt(
      reservation,
      exact recovery hold/explicit-no-recovery receipt,
      current recovery confirmation revision/digest,
      confirmed full inventory, accepted-progress, remaining inventory, and
        immutable manifest digests
    )
  FOR batch IN reservation.cloudDeletionManifest.remainingBatches
    coordinatorLease = renewOrAdoptEraseCoordinatorLease(
      reservation,
      purpose = cloudDeletionBatch,
      sequence = batch.index
    )
    IF coordinatorLease in [staleCoordinator, coordinatorLeaseKeyLost]
      RETURN cleanupPending
    recoveryEvidence = requireEraseRecoveryEvidenceBeforeNextDestructiveChild(
      reservation,
      privateICloud,
      exact accepted child/batch/deleted-set receipts plus immutable remaining
        cloud manifest and coordinator token/revision
    )
    IF recoveryEvidence == blockedRecoveryEvidence RETURN cleanupPending
    DELIVER this exact batch idempotently with coordinator owner/token/revision,
      typed recovery-evidence digest, and proof signed by the nonexportable lease
      key; server rejects stale/forged authority even for a valid batch ID
    CAS counts/cursor outside canonical store using the same server token and
      persist the exact accepted batch receipt before considering the next child
  coordinatorLease = renewOrAdoptEraseCoordinatorLease(
    reservation,
    purpose = cloudDeletionCompletion,
    sequence = reservation.nextLeaseRenewalSequence
  )
  IF coordinatorLease in [staleCoordinator, coordinatorLeaseKeyLost]
    RETURN cleanupPending
  terminalRecoveryEvidence =
    requireEraseRecoveryEvidenceBeforeNextDestructiveChild(
      reservation,
      privateICloud,
      exact all accepted batch receipts plus empty remaining manifest and current
        coordinator token/revision
    )
  IF terminalRecoveryEvidence == blockedRecoveryEvidence RETURN cleanupPending
  emptyInventoryReceipt = VERIFY expected empty payload inventory across all
    app-owned zones/documents/backups, allowing only the disclosed minimal control
    barrier, under coordinatorLease exact latest token/control revision
  IF emptyInventoryReceipt matches
    completionTransition = performControlEpochTransition(
      spec = (
        accountControlNamespace = reservation.cloudDeletionControlPlan
          .accountControlNamespace,
        controlZoneID = publication.controlZoneID,
        targetBindingScope = reservation.cloudDeletionControlPlan
          .exactSourceStoreCloudAndDeletionGenerationScope,
        target = account erase generation = deletionGeneration,
        expectedEpoch = coordinatorLease.exactCurrentEraseBarrierEpochAndControlRecordRevision,
        nextEpoch = eraseVerified(deletionGeneration),
        mutations = atomically publish minimal completion containing only
          generation/protocol/verified-at/retention and retire every exact
          registration generation in the satisfied ACK snapshot at authenticated
          completion fences; no device IDs enter the completion record,
        preconditions = exact emptyInventoryReceipt bound to that same latest
          lease token/revision,
          publication.barrierDigest, reservation.ackSnapshot.opaqueDigest,
          independent retention proof, terminalRecoveryEvidence, exact current
          coordinator owner/fencing token, and no takeover/cancel transition won,
        transitionAuthority =
          coordinatorLeaseContinuationAuthority(coordinatorLease)
      ),
      ownerOperationID = completionOperationID
    )
    completion = completionTransition.requireExactEraseVerifiedRecord()
    REQUIRE completion and every required retirement receipt are durable; crash
      retry adopts the exact operation/generation rather than publishing another
    RETURN reconcileAcceptedCloudEraseTerminalOutcome(
      reservation,
      completion,
      observerMode = initiatingErase
    )
  ELSE
    keep inspectable retryable/terminal failure and never claim completion
  FINALLY
    storeOperationLedger.releasePhaseLeaseIfOwner(
      reservation,
      cloudDeletionPhase
    )
END

FUNCTION previewPrivateCloudEraseTakeover(
  accountControlNamespace,
  deletionGeneration
)
  control = privateCloudControlPlane.fetchAuthenticatedAccountControlBootstrap(
    accountControlNamespace,
    deletionGeneration,
    include barrier/transition receipts, coordinator lease, ACK snapshot and
      dispositions, deletion-batch receipts, complete current payload inventory,
      and completion/cancel state
  )
  REQUIRE control.state == eraseBarrier and no eraseVerified/cancel transition
  REQUIRE current-protocol barrier has an authenticated exact coordinator lease
    record and it is expired by authenticated server time OR exact owner handoff
    is authenticated; client time cannot expire it. Missing lease is corrupt/
    legacy migration-repair state and is never takeover permission
  acceptedProgress = control.requireAuthenticatedDeletionBatchAndCheckpointReceipts(
    every coordinator owner/token in the barrier chain
  )
  remainingInventory = cloudAdapter
    .readOnlyAccountAuthenticatedTakeoverObservation(
    control.safeAccountBinding,
    control.barrierPublicationFence,
    acceptedProgress.exactReceiptChainRevision,
    includeAppOwnedCloudDocumentsAndBackups = true,
    mutationAuthority = none
  )
  REQUIRE observation is complete/server-fenced and explicitly nonauthorizing;
    it may populate a signed human preview but can never authorize deletion
  reconciledCompleteFrozenTarget = disjointUnion(
    remainingInventory,
    acceptedProgress.exactAcceptedDeletedSetEvidence
  )
  REQUIRE the union is disjoint, complete under the authenticated barrier-fenced
    observation/receipt chain, and every member belongs to the erased account/
    target scope. This receipt-fenced union becomes the signed takeover target;
    the privacy-minimal barrier does not invent/store a content inventory or count
  takeoverRecoveryMode =
    IF acceptedProgress is empty THEN beforeIrreversibleWork
    ELSE postPartialDeletion
  recoveryCandidates = recoveryPointLedger.currentSurvivingRecoveryOptionsForAccount(
    accountControlNamespace,
    requireCapability = losslessRestorable,
    requireCurrentStatus = [available, decryptable, compatible, fullCountReconciled],
    requireCompleteOriginalSourceCoverage = true
  )
  IF takeoverRecoveryMode == postPartialDeletion
    FILTER recoveryCandidates to verified points whose source snapshot/content
      digest covers the complete original frozen deletion target; a point made
      from only remaining payload is ineligible
  MATCH resolvedDecision(DEC-ERASE-RECOVERY-001)
    requireProtectedSurvivingRecoveryPoint:
      finishEraseAllowed = recoveryCandidates is not empty
      allowedRecoveryChoices = protect one or more exact complete candidates
    allowProceedWithoutProtectedRecoveryPoint:
      finishEraseAllowed = true
      allowedRecoveryChoices = protect one or more exact complete candidates
        OR one separately typed proceed-without-protected-recovery choice whose
        copy distinguishes no survivor vs available-but-unprotected and, after
        partial deletion, names exact accepted-deleted/remaining counts
  unresolvedRequired = control.ackSnapshot.required generations without accepted
    ACK or effective retirement disposition
  localRequired = unresolvedRequired owned by this installation's authenticated
    registration history and preserved key/operation evidence
  orphanRequired = unresolvedRequired - localRequired
  IF orphanRequired is not empty AND resolved takeover recovery authority/policy
    cannot retire and disposition every exact orphan generation
    RETURN TakeoverBlockedByOrphanRegistrations(exact safe generation counts)
  choices = []
  IF finishEraseAllowed choices += finishPrivateCloudErase
  IF control proves no payload-deletion batch was ever accepted
    choices += cancelEraseToLocalOnlyWithoutDeletingCloudPayload
  IF choices is empty
    RETURN TakeoverBlockedNoCompleteProtectedRecoveryPoint(
      acceptedProgress exact deleted/remaining counts
    )
  preview = signOperationalPreview(
    exact account/control zone/deletion generation/barrier/epoch and coordinator
      lease revision,
    immutable ACK snapshot/disposition and accepted deletion-batch/checkpoint
      receipt digests,
    fresh authoritative remaining inventory IDs/revisions/counts/digest plus
      reconciledCompleteFrozenTarget digest/counts derived from that disjoint union,
    takeoverRecoveryMode, exact eligible complete recovery receipts, resolved
      policy, finish-only allowed typed recovery choices, and explicit
      recoveryNotApplicableBecauseCancelDeletesNothing for the cancel choice,
    choices with explicit statement that cancel does not erase cloud payload and
      leaves the retired cloud generation quarantined,
    required typed phrase, issued-at, expiry
  )
  erasePreviewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION postTakeoverCASValidateOrReconfirm(
  reservation,
  command,
  acceptedTakeover,
  choice
)
  existing = storeOperationLedger.loadCurrentPostTakeoverCASValidationBasis(
    reservation,
    acceptedTakeover
  )
  IF existing exists
    REQUIRE it exactly binds accepted takeover operation/server fence/owner/token/
      lease revision, bound signed preview/recovery confirmation, signed progress/
      deleted/remaining/complete-target digests, and original choice lineage. The
      basis is either the
      no-change `PostTakeoverCASValidationReceipt` or the later immutable signed-
      reconfirmation receipt that supersedes the older preview observation
    IF existing is a signed-reconfirmation basis
      REQUIRE reservation's current continuation/manifest/recovery revisions and
        durable runnable task exactly match that receipt
    RETURN validated(
      existing,
      effectiveTerminalChoice = existing.reconfirmedEffectiveChoice OR choice;
        original choice is audit lineage and cannot override a later finish-only CAS
    )
  signedLeaseProgress = privateCloudControlPlane
    .fetchAuthenticatedDeterministicEraseBatchAndCheckpointReceipts(
      reservation exact barrier/deletion generation and full owner/token chain,
      expected deterministic batch derivation,
      transitionAuthority = coordinatorLeaseContinuationAuthority(
        acceptedTakeover.resultingCoordinatorLease
      )
    )
  signedLeaseRemainingInventory = cloudAdapter.completeInventoryAfterBarrier(
    reservation.safeAccountBinding,
    reservation.barrierPublicationFence,
    expectedCoordinatorFencingToken =
      acceptedTakeover.resultingCoordinatorLease.fencingToken,
    include app-owned zones/documents/backups
  )
  signedLeaseCompleteTarget = disjointUnion(
    signedLeaseRemainingInventory,
    signedLeaseProgress.exactAcceptedDeletedSetEvidence
  )
  IF signedLeaseProgress receipt chain OR signedLeaseRemainingInventory differs
    from command.boundPreview observation OR signedLeaseCompleteTarget differs from
    command.boundPreview.reconciledCompleteFrozenTarget
    IF choice == cancelEraseToLocalOnlyWithoutDeletingCloudPayload
      IF signedLeaseProgress proves any deletion batch was accepted
        storeOperationLedger.markNeedsTakeoverFinishOnlyReconfirmation(
          reservation,
          exact accepted/deleted/remaining evidence and complete target,
          reason = cancel became invalid after an earlier response-lost accepted
            batch; preserve new owner/lease but authorize no further deletion,
          require fresh signed finish-only preview/recovery choice for exact partial-
            deletion counts; cancel never reappears
        )
        RETURN EraseTakeoverNeedsFinishOnlyReconfirmation
      REQUIRE signedLeaseProgress proves zero accepted deletion batches
      storeOperationLedger.markNeedsTakeoverCancelDisclosureReconfirmation(
        reservation,
        exact retained inventory/counts/digest and zero-batch proof,
        require fresh signed retained-payload disclosure/typed cancel; recovery
          remains not-applicable because this branch deletes nothing
      )
      RETURN EraseTakeoverNeedsCancelDisclosureReconfirmation
    storeOperationLedger.markNeedsTakeoverRecoveryReconfirmation(
      reservation,
      exact signed-lease accepted/deleted/remaining/complete-target evidence,
      no deletion under the new owner has been attempted
    )
    RETURN EraseTakeoverNeedsReconfirmation
  validation = storeOperationLedger.attachPostTakeoverCASValidationReceiptIfAbsent(
    reservation,
    acceptedTakeover exact operation/server fence/owner/token/lease revision,
    command.boundPreview/recovery-confirmation digest,
    signedLeaseProgress,
    signedLeaseRemainingInventory,
    signedLeaseCompleteTarget,
    choice
  )
  RETURN validated(validation, effectiveTerminalChoice = choice)
END

FUNCTION commitPrivateCloudEraseTakeover(
  previewID,
  targetDeletionGeneration,
  choice,
  typedConfirmation,
  recoveryAcknowledgements,
  envelope
)
  command = storeOperationLedger.reserveOrLoad(
    kind = privateCloudEraseTakeover,
    operationID = envelope.operationID,
    idempotencyKey = envelope.idempotencyKey,
    commandDigest = envelope.commandDigest,
    accountControlNamespace = stableAccountControlNamespace(
      envelope.accountNamespace
    ),
    controlZoneID = envelope.controlZoneID,
    exact source account/store/cloud/deletion target scope from preflight,
    previewID,
    targetDeletionGeneration,
    choice
  )
  cancelOperationID = deterministicEraseCancelOperationID(
    command.operationID,
    command.accountControlNamespace,
    command.targetDeletionGeneration
  )
  completionOperationID = deterministicChildOperationID(
    command.operationID,
    "takeover-erase-verified",
    command.targetDeletionGeneration
  )
  acceptedTakeover = privateCloudControlPlane.fetchAcceptedTransitionForOwner(
    command.operationID,
    kind = eraseCoordinatorTakeover
  )
  acceptedCancel = privateCloudControlPlane.fetchAcceptedTransitionForOwner(
    cancelOperationID
  )
  acceptedCompletion = privateCloudControlPlane.fetchAcceptedTransitionForOwner(
    completionOperationID,
    kind = eraseVerified
  )
  REQUIRE acceptedCancel and acceptedCompletion cannot both exist for this deletion
    generation; conflicting terminal receipts are control-plane corruption
  IF acceptedCompletion exists
    REQUIRE acceptedTakeover exists and both authenticated receipts form one exact
      command/account/barrier/deletion/owner-token/lease/snapshot/empty-inventory/
      retirement chain
    reservation = storeOperationLedger
      .createOrAdoptTakeoverReservationFromTerminalReceipts(
        command,
        acceptedTakeover,
        acceptedCompletion,
        reconstruct only immutable protected control state; never require a live
          preview, current lease/key, manifest, or payload
      )
    RETURN reconcileAcceptedCloudEraseTerminalOutcome(
      reservation,
      acceptedCompletion,
      observerMode = takeover
    )
  IF acceptedCancel exists
    REQUIRE acceptedTakeover exists and both authenticated receipts form one exact
      command/account/barrier/deletion/lease/scope/generation/choice chain
    reservation = storeOperationLedger
      .createOrAdoptTakeoverReservationFromTerminalReceipts(
        command,
        acceptedTakeover,
        acceptedCancel,
        reconstruct only immutable protected control state; never require a live
          preview, payload, current lease ownership, or the old private key
      )
    RETURN reconcileAcceptedCloudEraseTerminalOutcome(
      reservation,
      acceptedCancel,
      observerMode = takeover
    )
  IF acceptedTakeover exists
    REQUIRE authenticated exact command/account/barrier/deletion/lease binding
    takeoverLeaseKey = storeOperationLedger
      .requireOrAdoptReservedCoordinatorLeaseKey(
        command,
        publicVerifier = acceptedTakeover.coordinatorLeasePublicVerifier
      )
    IF exact private key reservation is unavailable
      storeOperationLedger.markTakeoverLeaseKeyLostAwaitingFreshTakeover(
        command,
        acceptedTakeover exact owner/token/revision/public verifier/server expiry,
        REQUIRE this command can never sign a renewal/batch/completion/cancel and
          retry with its same operation key can only adopt this state
      )
      ensureEraseCoordinatorOwnerTerminalPoll(command, acceptedTakeover)
      ENQUEUE `surfaceFreshTakeoverAfterLostCoordinatorLeaseKey(command.id)` and RETURN
        TakeoverLeaseKeyRecoveryRequired; never use the readable lease record as
        authorization or silently mint a replacement key under the accepted token
    reservation = storeOperationLedger.createOrAdoptTakeoverReservationFromReceipt(
      command,
      acceptedTakeover,
      bound preview snapshot/recovery confirmation when present
    )
    ensureEraseCoordinatorOwnerTerminalPoll(reservation, acceptedTakeover)
    localBindingAssessment = deviceStoreCoordinator
      .assessExactLocalBindingForTakeover(command exact old account/store/cloud binding)
    IF localBindingAssessment is matchingLocalOrProtectedPriorBinding
      bootstrapReceipt = RUN/ADOPT
        bootstrapPrivateCloudControlStateForBoundAccount(
          command exact old account/store/cloud binding
        )
      REQUIRE bootstrapReceipt installed matching remote freeze plus local
        ACK/retirement/not-required disposition path
      storeOperationLedger.attachTakeoverLocalBootstrapReceipt(
        reservation,
        bootstrapReceipt
      )
    ELSE
      storeOperationLedger.attachAuthenticatedNoMatchingLocalBindingProof(
        reservation,
        localBindingAssessment exact account/store/cloud/generation evidence
      )
    currentValidationBasis = storeOperationLedger
      .loadCurrentPostTakeoverCASValidationBasis(reservation, acceptedTakeover)
    IF command has no bound signed preview/recovery snapshot AND
      currentValidationBasis is absent
      currentProgress = privateCloudControlPlane
        .fetchAuthenticatedDeterministicEraseBatchAndCheckpointReceipts(
          reservation exact barrier/deletion generation/full owner chain
        )
      IF choice == cancelEraseToLocalOnlyWithoutDeletingCloudPayload
        IF currentProgress proves any accepted deletion batch
          MARK reservation needsTakeoverFinishOnlyReconfirmation; cancel is
            irreversibly invalid and a fresh signed finish/recovery preview is needed
        ELSE
          MARK reservation needsTakeoverCancelDisclosureReconfirmation with exact
            zero-batch proof/current retained inventory; recovery is not applicable
      ELSE
        MARK reservation needsTakeoverRecoveryReconfirmation
      RETURN cleanupPending
    postCAS = postTakeoverCASValidateOrReconfirm(
      reservation,
      command,
      acceptedTakeover,
      choice
    )
    IF postCAS is not validated RETURN postCAS
    IF postCAS.effectiveTerminalChoice == finishPrivateCloudErase
      storeOperationLedger
        .buildOrAttachTakeoverRemainingManifestAndRunnableTaskAtomically(
        reservation,
        postCAS.exactSignedLeaseRemainingInventory,
        postCAS.exactAcceptedDeletionBatch/checkpoint receipts,
        deterministic task ID = deterministicChildOperationID(
          reservation.operationID,
          "continue-taken-over-private-cloud-erase",
          postCAS.validationBasisRevision
        )
      )
      REQUIRE manifest digest exactly matches the validated post-CAS receipt and
        excludes every accepted batch; durable task and manifest commit together, and
        response-loss adoption never skips this gate
      RETURN cleanupPending
    REQUIRE postCAS.effectiveTerminalChoice ==
      cancelEraseToLocalOnlyWithoutDeletingCloudPayload
    RETURN performOrAdoptDeterministicTakeoverCancelTransition(reservation)

  preview =
    IF command has boundVerifiedPreviewSnapshot
    THEN storeOperationLedger.requireBoundTakeoverPreview(command)
    ELSE erasePreviewStore.requireFresh(previewID)
  verifyOperationalPreview(
    preview,
    envelope,
    requireFresh = acceptedTakeover is absent
  )
  deletionGeneration = command.targetDeletionGeneration
  REQUIRE preview.deletionGeneration == deletionGeneration
  REQUIRE typedConfirmation exactly matches preview, choice, and the selected
    takeover recovery option
  IF choice == cancelEraseToLocalOnlyWithoutDeletingCloudPayload
    REQUIRE preview proves zero accepted deletion batches and recoveryAcknowledgements
      is empty/notApplicable; cancellation retains payload and is not gated as an
      irreversible erase
    takeoverRecoveryChoice = recoveryNotApplicableBecauseCancelDeletesNothing
  ELSE
    MATCH resolvedDecision(DEC-ERASE-RECOVERY-001)
      requireProtectedSurvivingRecoveryPoint:
        REQUIRE recoveryAcknowledgements selects a nonempty exact subset of
          preview.eligibleCompleteRecoveryReceipts
        takeoverRecoveryChoice =
          protectExactRecoveryPoints(selected exact receipts)
      allowProceedWithoutProtectedRecoveryPoint:
        REQUIRE recoveryAcknowledgements selects exactly one allowed preview choice:
          protectExactRecoveryPoints(nonempty exact eligible subset)
          | proceedWithoutRecovery(exact mode/partition/deleted/remaining-bound
              typed acknowledgement)
        takeoverRecoveryChoice = selected exact typed choice
    IF preview.takeoverRecoveryMode == postPartialDeletion
      AND takeoverRecoveryChoice == protectExactRecoveryPoints
      REQUIRE every selected receipt proves the complete original frozen deletion-
        target digest, not only authoritative remaining payload
  initialTakeoverRecoveryConfirmation = (
    revision = 1,
    typedChoice = takeoverRecoveryChoice,
    selected exact safe complete receipts when protected,
    immutable mode/partition/deleted/remaining no-recovery acknowledgement when
      proceeding without recovery, or exact zero-batch cancel-not-applicable proof
  )
  storeOperationLedger.bindTakeoverPreviewAndConfirmationIfAbsent(
    command,
    preview.immutableFieldsRequiredForCommit,
    digest(typedConfirmation, recoveryAcknowledgements, choice),
    initialCASVersionedRecoveryConfirmation = initialTakeoverRecoveryConfirmation
  )
  REQUIRE current system iCloud account authenticates the exact namespace
  REQUIRE takeover authority is either an exact active registration/proof or the
    separately resolved DEC-DEVICE-REGISTRY-001 person/system-account recovery
    proof that participates in the same account-epoch CAS; if neither exists,
    takeover remains architecture-blocked rather than inventing authority
  REQUIRE if preview has unresolved orphan generations, typed resolved recovery
    authority is selected; active-registration-only takeover is allowed only
    when every unresolved required generation is locally ACK-capable on this
    installation—exact preserved signing key plus installed barrier freeze/old-
    work disposition—or already dispositioned
  transitionAuthority =
    IF preview has any unresolved orphan or keyless required generation
    THEN typedResolvedPersonSystemRecovery
    ELSE IF exact active registration is available
    THEN deviceRegistrationAuthority
    ELSE typedResolvedPersonSystemRecovery
  localBindingAssessment = deviceStoreCoordinator
    .assessExactLocalBindingForTakeover(preview exact old account/store/cloud binding)
  IF localBindingAssessment is matchingLocalOrProtectedPriorBinding
    bootstrapReceipt = RUN/ADOPT
      bootstrapPrivateCloudControlStateForBoundAccount(
        preview exact old account/store/cloud binding
      )
    REQUIRE bootstrapReceipt installed matching remote freeze plus local
      old-work disposition and ACK/retirement path
    storeOperationLedger.attachTakeoverLocalBootstrapReceipt(
      command,
      bootstrapReceipt
    )
  ELSE
    storeOperationLedger.attachAuthenticatedNoMatchingLocalBindingProof(
      command,
      localBindingAssessment exact account/store/cloud/generation evidence
    )
  REQUIRE a fresh read-only account-authenticated server-fenced observation,
    ACK/deletion receipts, and lease revision exactly match preview. For finish,
    also require recovery partition, selected receipt availability/full-snapshot
    coverage, and typed recovery choice; for cancel require exact zero-batch
    recovery-not-applicable proof. This pre-CAS observation authorizes no deletion
  IF choice == cancelEraseToLocalOnlyWithoutDeletingCloudPayload
    REQUIRE server still proves zero accepted deletion batches

  IF command.takeoverTransitionSpec is absent
    takeoverLeaseKey = storeOperationLedger.reserveOrAdoptCoordinatorLeaseKey(
      command,
      generation = preview.coordinatorFencingToken + 1,
      keyPlanRevision = command.nextUnacceptedTakeoverKeyPlanRevision,
      generate nonexportable private key and nonsecret unidentifying verifier
    )
    storeOperationLedger.attachTakeoverTransitionSpecIfAbsent(
      command,
      exact preview account/control zone/deletion scope and expected barrier epoch/
        coordinator lease revision,
      next epoch with higher random owner nonce/fencing token,
      privacy-minimal lease mutation containing takeoverLeaseKey.publicVerifier,
      exact preconditions/transitionAuthority/choice,
      localOnlyAuthorizationAttachment = takeoverLeaseKey.opaqueHandle
    )
  ELSE
    // Existing verifier-bearing attempts are receipt-first and immutable. Missing
    // local key material is handled only after proving the exact attempt absent.
    takeoverLeaseKey = storeOperationLedger.loadExactCoordinatorLeaseKeyForSpec(
      command.takeoverTransitionSpec
    )

  TRY
    takeoverTransition = performControlEpochTransition(
      spec = command.takeoverTransitionSpec,
      ownerOperationID = command.operationID
    )
  CATCH leaseEstablishmentKeyUnavailableBeforeAcceptance
    REQUIRE no exact takeover transition receipt exists for this attempt
    storeOperationLedger.abandonUnacceptedTakeoverKeyAndAllocateNewAttempt(
      command,
      new nonexportable key/verifier and transition attempt; preserve signed
        preview, choice, recovery confirmation, barrier, and deletion generation
    )
    RETURN EraseTakeoverCleanupPending
  acceptedTakeoverLeaseKey = storeOperationLedger
    .loadExactCoordinatorLeaseKeyMatching(
      takeoverTransition.resultingCoordinatorLease.publicVerifier,
      command.takeoverTransitionSpec
    )
  IF acceptedTakeoverLeaseKey is unavailable
    storeOperationLedger.markTakeoverLeaseKeyLostAwaitingFreshTakeover(
      command,
      takeoverTransition exact accepted owner/token/revision/verifier/expiry,
      never generate a same-token replacement key
    )
    ensureEraseCoordinatorOwnerTerminalPoll(
      command,
      takeoverTransition.authenticatedServerReceipt
    )
    ENQUEUE surfaceFreshTakeoverAfterLostCoordinatorLeaseKey(command.id)
    RETURN TakeoverLeaseKeyRecoveryRequired
  reservation = storeOperationLedger.createOrAdoptTakeoverReservation(
    command.operationID,
    takeoverTransition exact lease/fencing token,
    reconstructed immutable control plan and safe account binding,
    authoritative remaining inventory plus accepted deletion receipts,
    completeFrozenDeletionTarget =
      command.boundPreview.reconciledCompleteFrozenTarget,
    bound signed preview and exact CAS-versioned typed recovery confirmation,
    transitionAuthority receipt for later renewal/completion,
    acceptedTakeoverLeaseKey.opaqueHandle bound to the accepted public verifier,
    no dependency on the lost initiator's local store or manifest
  )
  ensureEraseCoordinatorOwnerTerminalPoll(
    reservation,
    takeoverTransition.authenticatedServerReceipt
  )
  postCAS = postTakeoverCASValidateOrReconfirm(
    reservation,
    command,
    takeoverTransition.authenticatedServerReceipt,
    choice
  )
  IF postCAS is not validated RETURN postCAS
  IF postCAS.effectiveTerminalChoice == finishPrivateCloudErase
    storeOperationLedger
      .buildOrAttachTakeoverRemainingManifestAndRunnableTaskAtomically(
        reservation,
        exact signed-lease remaining inventory =
          postCAS.exactSignedLeaseRemainingInventory,
        accepted batch/checkpoint receipts =
          postCAS.exactAcceptedDeletionBatch/checkpoint receipts,
        deterministic task ID = deterministicChildOperationID(
          reservation.operationID,
          "continue-taken-over-private-cloud-erase",
          postCAS.validationBasisRevision
        ),
        require current coordinator fencing token
      )
    REQUIRE immutable manifest excludes every accepted batch and durable runnable
      task is fenced by the new owner/token. The lost initiator's stale token cannot
      delete, complete, cancel, or checkpoint
    RETURN EraseTakeoverCleanupPending

  REQUIRE postCAS.effectiveTerminalChoice ==
    cancelEraseToLocalOnlyWithoutDeletingCloudPayload
  RETURN performOrAdoptDeterministicTakeoverCancelTransition(reservation)
END

FUNCTION performOrAdoptDeterministicTakeoverCancelTransition(reservation)
  cancelOperationID = deterministicEraseCancelOperationID(
    reservation.originalTakeoverCommandOperationID,
    reservation.accountControlNamespace,
    reservation.deletionGeneration
  )
  acceptedCancel = privateCloudControlPlane.fetchAcceptedTransitionForOwner(
    cancelOperationID,
    kind = eraseCancelledToLocalOnly
  )
  IF acceptedCancel exists
    REQUIRE authenticated receipt exactly chains from reservation's accepted
      takeover/barrier/owner token and binds zero accepted deletion batches, retained-
      inventory disclosure/typed confirmation, AckSnapshot retirements, and scope
    RETURN reconcileAcceptedCloudEraseTerminalOutcome(
      reservation,
      acceptedCancel,
      observerMode = takeover
    )
  lease = renewOrAdoptEraseCoordinatorLease(
    reservation,
    purpose = takeoverCancel,
    sequence = reservation.nextLeaseRenewalSequence
  )
  IF lease in [staleCoordinator, coordinatorLeaseKeyLost] RETURN cleanupPending
  progress = privateCloudControlPlane
    .fetchAuthenticatedDeterministicEraseBatchAndCheckpointReceipts(
      reservation exact barrier/deletion generation/full owner chain
    )
  REQUIRE progress proves zero accepted deletion batches and exactly matches the
    signed cancel-disclosure confirmation; otherwise mark finish-only reconfirmation
    and publish no cancel
  cancelTransition = performControlEpochTransition(
    spec = (
      exact account/control zone/source cloud/deletion scope,
      expectedEpoch = current eraseBarrier plus lease revision,
      nextEpoch = eraseCancelledToLocalOnly(reservation.deletionGeneration),
      mutations = minimal authenticated cancel-to-local-only completion plus exact
        retirement/target disposition of every required AckSnapshot generation;
        retain payload in the disclosed quarantined retired cloud generation,
      preconditions = exact zero-batch receipt chain, retained-inventory disclosure/
        typed cancel confirmation, current lease owner/token/revision, no terminal,
      transitionAuthority = coordinatorLeaseContinuationAuthority(lease)
    ),
    ownerOperationID = cancelOperationID
  )
  cancel = cancelTransition.requireExactEraseCancelledToLocalOnlyRecord()
  REQUIRE cancel authenticated/durable and exactly matches reservation; response
    loss is adopted by the deterministic transition receipt before current gates
  RETURN reconcileAcceptedCloudEraseTerminalOutcome(
    reservation,
    cancel,
    observerMode = takeover
  )
END

FUNCTION previewTakeoverPostCASReconfirmation(reservationID)
  reservation = storeOperationLedger.requireState(
    reservationID,
    one of [
      needsTakeoverRecoveryReconfirmation,
      needsTakeoverFinishOnlyReconfirmation,
      needsTakeoverCancelDisclosureReconfirmation
    ]
  )
  lease = privateCloudControlPlane.requireAuthenticatedExactCoordinatorLease(
    reservation exact barrier/deletion generation/owner/token/verifier/revision
  )
  REQUIRE exact local nonexportable key matches lease.publicVerifier; otherwise
    enter lost-key terminal-poll/fresh-takeover path
  progress = privateCloudControlPlane
    .fetchAuthenticatedDeterministicEraseBatchAndCheckpointReceipts(
      reservation exact full owner/token chain
    )
  remaining = cloudAdapter.completeInventoryAfterBarrier(
    reservation.safeAccountBinding,
    reservation.barrierPublicationFence,
    expectedCoordinatorFencingToken = lease.fencingToken,
    include app-owned zones/documents/backups
  )
  completeTarget = disjointUnion(
    remaining,
    progress.exactAcceptedDeletedSetEvidence
  )
  MATCH reservation.state
    needsTakeoverCancelDisclosureReconfirmation:
      REQUIRE progress proves zero accepted deletion batches
      choices = [cancelEraseToLocalOnlyWithoutDeletingCloudPayload]
      recoveryChoices = [recoveryNotApplicableBecauseCancelDeletesNothing]
      disclosure = exact retained inventory/counts/digest; cancel erases no payload
    needsTakeoverFinishOnlyReconfirmation:
      REQUIRE progress proves one or more accepted deletion batches
      choices = [finishPrivateCloudErase]  // cancel can never reappear
      recoveryChoices = resolved finish choices for postPartialDeletion, requiring
        complete original-target recovery coverage or an exact partial-deletion
        proceed-without-protected-recovery acknowledgement when policy permits
    needsTakeoverRecoveryReconfirmation:
      REQUIRE reservation original choice == finishPrivateCloudErase
      choices = [finishPrivateCloudErase]
      recoveryChoices = resolved choices for exact before/after-partial mode
  preview = signOperationalPreview(
    reservation/accepted takeover operation and current lease exact fields,
    exact progress/deleted/remaining/complete-target IDs/counts/digests,
    prior preview/confirmation/manifest revisions and immutable barrier/scope,
    choices, recoveryChoices, disclosure,
    required typed phrase/acknowledgements, issuedAt, expiresAt
  )
  erasePreviewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION commitTakeoverPostCASReconfirmation(
  reservationID,
  signedPreviewID,
  choice,
  typedConfirmation,
  recoveryAcknowledgements
)
  reservation = storeOperationLedger.acquirePhaseLease(
    reservationID,
    phase = takeoverPostCASReconfirmation
  )
  TRY
    acceptedReconfirmation = storeOperationLedger
      .loadTakeoverPostCASReconfirmationReceipt(reservation)
    IF acceptedReconfirmation exists
      REQUIRE it immutably binds this accepted takeover/owner/token/lease, the exact
        choice, supplied typed-confirmation/recovery-acknowledgement digest, signed
        progress/deleted/remaining/complete-target evidence, recovery/manifest/
        continuation revisions, and prior reconfirmation state
      REQUIRE it is reservation's current post-CAS validation basis
      IF acceptedReconfirmation.choice == finishPrivateCloudErase
        REQUIRE its deterministic remaining manifest and fenced durable
          `continueTakenOverPrivateCloudErase` task committed atomically with it
        RETURN EraseTakeoverCleanupPending
      REQUIRE acceptedReconfirmation.choice ==
        cancelEraseToLocalOnlyWithoutDeletingCloudPayload
      RETURN performOrAdoptDeterministicTakeoverCancelTransition(reservation)
    preview = erasePreviewStore.requireFreshSigned(signedPreviewID)
    REQUIRE preview exact reservation/state/accepted takeover/lease/barrier/scope/
      progress/deleted/remaining/target and prior revisions still match current
      authenticated server state; a lease change makes it stale
    REQUIRE choice is the sole choice allowed by preview and typedConfirmation exact
    IF choice == cancelEraseToLocalOnlyWithoutDeletingCloudPayload
      REQUIRE preview/state prove zero accepted deletion batches and recovery
        acknowledgement is exactly not-applicable
      storeOperationLedger
        .compareAndSetTakeoverCancelDisclosureConfirmationAndValidationBasis(
        reservation,
        preview prior revision,
        exact retained-inventory disclosure/zero-batch proof/typed confirmation,
        immutable `PostTakeoverCASReconfirmationReceipt` containing accepted
          owner/token/lease, signed progress/remaining/complete-target digests,
          choice/input digest, and new validation-basis revision
      )
      RETURN performOrAdoptDeterministicTakeoverCancelTransition(reservation)
    REQUIRE choice == finishPrivateCloudErase
    selectedRecovery = validateExactResolvedTakeoverRecoveryChoice(
      preview,
      recoveryAcknowledgements,
      require complete-original-target coverage after partial deletion
    )
    storeOperationLedger
      .compareAndSetTakeoverFinishContinuationManifestValidationAndRunnableTask(
      reservation,
      preview prior revisions,
      terminalChoice = finishPrivateCloudErase,
      reason = original finish reconfirmed OR cancel irreversibly became finish-only,
      exact current progress/deleted evidence,
      deterministic versioned manifest from preview.remaining,
      next CAS-versioned recovery confirmation = selectedRecovery,
      immutable `PostTakeoverCASReconfirmationReceipt` containing accepted owner/
        token/lease, signed progress/deleted/remaining/complete-target digests,
        choice/input digest and new validation-basis/continuation revisions,
      durable runnable task ID = deterministicChildOperationID(
        reservation.operationID,
        "continue-taken-over-private-cloud-erase",
        next validation-basis revision
      ),
      atomically preserve every accepted receipt, install manifest/receipt/task, and
        never rewind deleted work
    )
    RETURN EraseTakeoverCleanupPending
  FINALLY
    storeOperationLedger.releasePhaseLeaseIfOwner(
      reservation,
      takeoverPostCASReconfirmation
    )
END

JOB surfaceFreshTakeoverAfterLostCoordinatorLeaseKey(ownerID)
  owner = storeOperationLedger.requireCoordinatorOwnerState(
    ownerID,
    state in [coordinatorLeaseKeyLost, takeoverLeaseKeyLostAwaitingFreshTakeover]
  )
  accepted = owner.requireAuthenticatedAcceptedCoordinatorAuthorityReceipt(
    initialEraseBarrierPublication OR eraseCoordinatorTakeover
  )
  REQUIRE accepted exactly matches the recorded owner/token/verifier and no local
    private key can be recovered for that verifier
  terminalPointer = privateCloudControlPlane.fetchAuthenticatedTerminalEraseOutcome(
    owner.accountControlNamespace,
    owner.targetDeletionGeneration
  )
  IF terminalPointer exists
    terminal = privateCloudControlPlane.fetchTransitionReceiptByDeterministicID(
      owner.accountControlNamespace,
      owner.controlZoneID,
      terminalPointer.deterministicTerminalOperationID
    )
    REQUIRE terminal is the exact authenticated immutable transition receipt named
      by terminalPointer and chains through the same barrier/deletion generation;
      a generation-level pointer alone is not terminal authority
    reconciliationReservation = storeOperationLedger
      .createOrAdoptCloudEraseTerminalReconciliationState(
        observingOwner = owner,
        acceptedCoordinatorAuthorityReceipt = accepted,
        terminalTransitionReceipt = terminal,
        reconstruct exact protected account/control zone/source binding/barrier/
          AckSnapshot/disposition state from authenticated control records; never
          require the old payload, live preview, current lease, or private key
      )
    RETURN reconcileAcceptedCloudEraseTerminalOutcome(
      reconciliationReservation,
      terminal,
      observerMode = owner is initiating erase ? initiatingErase : takeover
    )
  currentLease = privateCloudControlPlane.fetchAuthenticatedCoordinatorLease(
    owner exact account/control zone/deletion generation
  )
  IF currentLease.fencingToken > accepted.fencingToken
    MARK owner supersededByAuthenticatedHigherTakeover; DELETE/verify any stale
      local key handle; ensure the durable exact-scope owner terminal poll;
      RETURN without adopting the new owner's authority
  IF currentLease is not expired by authenticated server time
    RESCHEDULE no later than its disclosed expiry boundary; RETURN waiting
  freshPreview = previewPrivateCloudEraseTakeover(
    owner.accountControlNamespace,
    owner.targetDeletionGeneration
  )
  PERSIST a user-visible `fresh takeover required` action bound to freshPreview;
    it requires a new operation/idempotency key, fresh typed confirmation, and
    whichever active-registration or resolved recovery authority is valid now.
    Never auto-submit the fresh takeover or reuse the lost-key owner operation
  RETURN TakeoverLeaseKeyRecoveryRequired(freshPreview.id)
END

FUNCTION previewTakenOverEraseInventoryAndRecovery(reservationID)
  reservation = storeOperationLedger.requireActiveTakeover(reservationID)
  lease = renewOrAdoptEraseCoordinatorLease(
    reservation,
    purpose = takeoverPreview,
    sequence = reservation.nextLeaseRenewalSequence
  )
  IF lease in [staleCoordinator, coordinatorLeaseKeyLost]
    RETURN TakeoverLeaseAuthorityUnavailable
  currentProgress = privateCloudControlPlane
    .fetchAuthenticatedDeterministicEraseBatchAndCheckpointReceipts(
      reservation exact barrier/deletion generation/full owner-token chain,
      expected deterministic batch derivation
    )
  storeOperationLedger.adoptEraseBatchProgressOnce(reservation, currentProgress)
  currentRemainingInventory = cloudAdapter.completeInventoryAfterBarrier(
    reservation.safeAccountBinding,
    reservation.barrierPublicationFence,
    expectedCoordinatorFencingToken = lease.fencingToken
  )
  REQUIRE disjointUnion(
    currentRemainingInventory,
    currentProgress.exactAcceptedDeletedSetEvidence
  ) equals reservation.completeFrozenDeletionTargetDigest/counts
  mode = IF currentProgress is empty THEN beforeIrreversibleWork
    ELSE postPartialDeletion
  eligibleRecovery = recoveryPointLedger.currentSurvivingRecoveryOptionsForAccount(
    reservation.accountControlNamespace,
    requireCapability = losslessRestorable,
    requireCurrentStatus = [available, decryptable, compatible, fullCountReconciled],
    requireCompleteOriginalSourceCoverage = true
  )
  IF mode == postPartialDeletion
    FILTER eligibleRecovery to receipts covering the complete original frozen
      deletion target; remaining-only snapshots are ineligible
  MATCH resolvedDecision(DEC-ERASE-RECOVERY-001)
    requireProtectedSurvivingRecoveryPoint:
      IF eligibleRecovery is empty RETURN TakeoverBlockedNoCompleteRecoveryPoint
      allowedTypedChoices = protect exact eligible receipt(s)
    allowProceedWithoutProtectedRecoveryPoint:
      allowedTypedChoices = protect exact eligible receipt(s) OR accurate typed
        no-protected-recovery choice bound to mode/partition/deleted/remaining
  preview = signOperationalPreview(
    reservation ID/revision, barrier/AckSnapshot/deletion generation,
    lease exact owner/token/revision, current accepted batch/deleted-set receipts,
    prior and current remaining inventory/manifest plus reconciled-full digests,
    mode, prior recovery-confirmation revision, exact eligible complete recovery
      receipts, and allowed typed choices,
    no scope/generation/already-deleted rewind or widening,
    required typed phrase, issuedAt, expiresAt
  )
  erasePreviewStore.persistOperationalPreview(preview)
  RETURN preview
END

FUNCTION reconfirmTakenOverEraseInventoryAndRecovery(
  reservationID,
  signedUpdatedPreviewID,
  typedConfirmation,
  recoveryAcknowledgements
)
  reservation = storeOperationLedger.acquirePhaseLease(
    reservationID,
    phase = takeoverInventoryReconfirmation
  )
  TRY
    REQUIRE reservation is active takeover and no terminal erase outcome exists
    lease = renewOrAdoptEraseCoordinatorLease(
      reservation,
      purpose = takeoverReconfirmation,
      sequence = reservation.nextLeaseRenewalSequence
    )
    IF lease in [staleCoordinator, coordinatorLeaseKeyLost]
      RETURN TakeoverLeaseAuthorityUnavailable
    preview = erasePreviewStore.requireExactReservationPreview(
      signedUpdatedPreviewID,
      reservationID
    )
    REQUIRE preview binds exact barrier/deletion generation/AckSnapshot, current
      coordinator token/revision, already accepted batch receipts, prior remaining
      inventory/manifest and recovery-confirmation revisions; it can update only
      fresh authoritative remaining inventory and exact complete recovery receipts
    REQUIRE typed confirmation/acknowledgements match preview; scope, barrier,
      generation, already-deleted set, and accepted batch receipts cannot widen,
      rewind, or change
    currentProgress = privateCloudControlPlane
      .fetchAuthenticatedDeterministicEraseBatchAndCheckpointReceipts(
        reservation exact barrier/deletion generation/full owner-token chain,
        expected deterministic batch derivation
      )
    REQUIRE currentProgress exactly matches preview accepted batch/deleted-set
      evidence; response-lost receipts are adopted before this comparison
    current = cloudAdapter.completeInventoryAfterBarrier(
      reservation.safeAccountBinding,
      reservation.barrierPublicationFence,
      expectedCoordinatorFencingToken = lease.fencingToken
    )
    REQUIRE current exactly matches preview updated remaining inventory AND
      disjointUnion(current, currentProgress.exactAcceptedDeletedSetEvidence)
        equals reservation.completeFrozenDeletionTargetDigest/counts
    recoveryEvidence =
      MATCH preview.updatedTypedRecoveryChoice
        protectExactRecoveryPoints:
          REQUIRE selected receipts are in preview eligible set and, when any
            batch is accepted, each covers the complete original frozen target
          newHold = recoveryPointLedger.acquireOrAdoptSurvivalHold(
            reservation.operationID,
            preview updated recovery receipts/revision,
            requiredThrough = takeover terminal outcome
          )
          REQUIRE newHold exactly matches and guarantees retention
          YIELD newHold
        proceedWithoutRecovery:
          REQUIRE resolved policy permits it and preview/typed confirmation
            contains exact immutable mode/partition/deleted/remaining-bound
            explicit-no-protected-recovery acknowledgement
          YIELD noRecoveryAcknowledgementReceipt
    storeOperationLedger.atomicReplaceTakeoverRemainingManifestAndRecovery(
      reservation,
      expected lease/prior inventory/manifest/recovery revision or explicit none,
      current remaining inventory, accepted deleted-set evidence, and immutable
        versioned remaining manifest preserving every accepted child,
      new CAS-versioned typed recovery confirmation and recoveryEvidence
    )
    release superseded hold only after new hold and reservation CAS commit
    MARK takeover deletion runnable
    RETURN EraseTakeoverCleanupPending
  FINALLY
    storeOperationLedger.releasePhaseLeaseIfOwner(
      reservation,
      takeoverInventoryReconfirmation
    )
END

JOB continueTakenOverPrivateCloudErase(reservationID)
  reservation = storeOperationLedger.acquirePhaseLease(
    reservationID,
    phase = takeoverCloudDeletion
  )
  TRY
    completionOperationID = deterministicChildOperationID(
      reservation.operationID,
      "takeover-erase-verified",
      reservation.deletionGeneration
    )
    acceptedCompletion = privateCloudControlPlane
      .fetchAcceptedTransitionForOwner(completionOperationID, kind = eraseVerified)
    IF acceptedCompletion exists
      REQUIRE authenticated exact takeover/barrier/deletion/snapshot/empty-
        inventory/retirement binding
      RETURN reconcileAcceptedCloudEraseTerminalOutcome(
        reservation,
        acceptedCompletion,
        observerMode = takeover
      )
    REQUIRE reservation is a takeover with authenticated already-published erase
      barrier/transition receipt, immutable AckSnapshot, safe account binding,
      current server coordinator owner/fencing token, and no dependency on any
      initiating device's source freeze, canonical request, key, or manifest
    lease = renewOrAdoptEraseCoordinatorLease(
      reservation,
      purpose = takeoverContinuation,
      sequence = reservation.nextLeaseRenewalSequence
    )
    IF lease in [staleCoordinator, coordinatorLeaseKeyLost]
      RETURN cleanupPending
    REQUIRE every later query/batch/checkpoint/transition carries lease token
    recoveryConfirmation =
      reservation.requireCurrentCASVersionedRecoveryConfirmation()
    MATCH recoveryConfirmation.typedChoice
      protectExactRecoveryPoints:
        IF reservation has no takeoverRecoverySurvivalHold
          hold = recoveryPointLedger.acquireOrAdoptSurvivalHold(
            ownerOperationID = reservation.operationID,
            scope = privateICloudTakeover,
            exact IDs/destinations/source/content digests =
              recoveryConfirmation.selectedExactCompleteRecoveryReceipts,
            requiredThrough = takeover terminal outcome
          )
          IF hold does not exactly match or cannot guarantee retention
            MARK takeover needs signed recovery reconfirmation before next batch;
            RETURN cleanupPending
          storeOperationLedger.attachTakeoverRecoverySurvivalHold(
            reservation,
            hold,
            recoveryConfirmation exact revision/digest
          )
        ELSE REQUIRE hold remains valid and exact current recovery revision
        takeoverRecoveryEvidence = exact hold plus confirmation revision/digest
      proceedWithoutRecovery:
        REQUIRE resolved policy permits it and recoveryConfirmation plus the
          bound signed takeover preview have the exact mode/partition/deleted/
          remaining explicit-no-recovery acknowledgement
        takeoverRecoveryEvidence = immutable no-recovery acknowledgement digest;
          no hold is created

    locallyAckCapableSet = deviceState
      .protectedAuthenticatedRegistrationHistory(
        reservation.accountControlNamespace
      )
      .exactTuplesWithPreservedSigningKeyAndInstalledBarrierFreezeDisposition(
        reservation.barrierPublicationFence,
        reservation.exactOldStoreCloudBinding
      )

    FOR required IN reservation.ackSnapshot.requiredRegistrationGenerations
      disposition = privateCloudControlPlane.fetchExactAckOrRetirementDisposition(
        required,
        reservation exact target scope
      )
      IF disposition is absent
        IF required is in locallyAckCapableSet
          bootstrapReceipt = reservation.takeoverLocalBootstrapReceipt
            OR RUN/ADOPT bootstrapPrivateCloudControlStateForBoundAccount(
              reservation exact old account/store/cloud binding
            )
          REQUIRE bootstrapReceipt installed this exact binding freeze,
            quarantined all local old-origin work, and preserved the required
            generation's key/activation operation receipt
          intent = remoteEraseControlLedger.requireOrCreateExactScopedAckIntent(
            required,
            reservation AckSnapshot/barrier/target,
            local frozen-source/old-work disposition receipt
          )
          disposition = deliverControlAckIntent(intent.id)
          IF not yet accepted RETURN cleanupPendingWithLocalAck(required)
        ELSE
          REQUIRE resolved takeover policy plus explicit signed confirmation
            permits person/system-authority retirement of this exact unreachable
            generation; otherwise RETURN cleanupPendingWithOrphanRegistration(
              required
            )
          retirement = retireDeviceRegistration(
            retirementOperationID = deterministicChildOperationID(
              reservation.operationID,
              "takeover-orphan-retirement",
              required.id/generation
            ),
            accountControlNamespace = reservation.accountControlNamespace,
            registration = required exact ID/generation/state/verifier and
              snapshot policy,
            confirmationOrPolicyEvidence = reservation.takeoverConfirmation,
            exactOriginWorkDispositionReceipt = none because this device is not
              the origin; server retirement fence query must discover its
              accepted work,
            transitionAuthority =
              reservation.typedResolvedPersonSystemRecovery
          )
          acceptedWrites = privateCloudControlPlane
            .authoritativeWritesFromOriginThroughFence(
              required exact tuple,
              retirement.effectiveFence,
              reservation target scope
            )
          REQUIRE complete/authenticated query; merge its exact stable IDs/
            revisions into takeover authoritative inventory or reject by barrier
          disposition = persist target-specific retirement disposition bound to
            retirement, acceptedWrites digest/fence, barrier, and snapshot
      ATTACH exact immutable disposition to takeover control ledger
    REQUIRE exactAckSnapshotSatisfied(reservation.ackSnapshot)
    REQUIRE independent retention and exactly one typed takeoverRecoveryEvidence
      variant is valid

    serverBatchProgress = privateCloudControlPlane
      .fetchAuthenticatedDeterministicEraseBatchAndCheckpointReceipts(
        reservation exact account/control zone/barrier/deletion generation,
        reservation.fullCoordinatorOwnerTokenChain,
        expected deterministic batch-ID/payload derivation
      )
    REQUIRE every response-lost batch/checkpoint from the initiating owner and
      every takeover owner is authenticated and exactly bound; atomically adopt
      these receipts before reading inventory or selecting remainingBatches
    storeOperationLedger.adoptEraseBatchProgressOnce(
      reservation,
      serverBatchProgress
    )
    remainingInventory = cloudAdapter.completeInventoryAfterBarrier(
      reservation.safeAccountBinding,
      reservation.barrierPublicationFence,
      expectedCoordinatorFencingToken = lease.fencingToken,
      include app-owned zones/documents/backups
    )
    REQUIRE disjointUnion(
      remainingInventory,
      serverBatchProgress.exactAcceptedDeletedSetEvidence
    ) exactly equals the bound complete frozen-target digest/counts and current
      CAS-versioned remaining manifest. Any unexplained change requires a fresh
      signed takeover inventory/recovery reconfirmation before more deletion
    FOR batch IN reservation.currentRemainingManifest.remainingBatches
      lease = renewOrAdoptEraseCoordinatorLease(
        reservation,
        purpose = takeoverDeletionBatch,
        sequence = batch.index
      )
      IF lease in [staleCoordinator, coordinatorLeaseKeyLost]
        RETURN cleanupPending
      batchRecoveryEvidence =
        requireEraseRecoveryEvidenceBeforeNextDestructiveChild(
          reservation,
          privateICloudTakeover,
          exact accepted receipts/deleted set/current remaining manifest/lease
        )
      IF batchRecoveryEvidence == blockedRecoveryEvidence RETURN cleanupPending
      DELIVER only this immutable remaining batch with lease token, typed recovery-
        evidence digest, and nonexportable-key proof; CAS its checkpoint and adopt
        response loss before considering the next child
    lease = renewOrAdoptEraseCoordinatorLease(
      reservation,
      purpose = takeoverDeletionCompletion,
      sequence = reservation.nextLeaseRenewalSequence
    )
    IF lease in [staleCoordinator, coordinatorLeaseKeyLost]
      RETURN cleanupPending
    terminalTakeoverRecoveryEvidence =
      requireEraseRecoveryEvidenceBeforeNextDestructiveChild(
        reservation,
        privateICloudTakeover,
        exact all accepted receipts/deleted set/empty remaining manifest/lease
      )
    IF terminalTakeoverRecoveryEvidence == blockedRecoveryEvidence
      RETURN cleanupPending
    VERIFY empty payload inventory with the current token
    completionTransition = performControlEpochTransition(
      spec = exact takeover account/zone/deletion scope,
        expectedEpoch = current eraseBarrier plus coordinator lease revision,
        nextEpoch = eraseVerified(deletionGeneration),
        mutations = minimal completion plus exact snapshot registration
          retirements,
        preconditions = empty inventory/ACK/retention/
          terminalTakeoverRecoveryEvidence/lease receipts,
        transitionAuthority = coordinatorLeaseContinuationAuthority(lease),
      ownerOperationID = completionOperationID
    )
    completion = completionTransition.requireExactEraseVerifiedRecord()
    REQUIRE completion durable
    RETURN reconcileAcceptedCloudEraseTerminalOutcome(
      reservation,
      completion,
      observerMode = takeover
    )
  FINALLY
    storeOperationLedger.releasePhaseLeaseIfOwner(
      reservation,
      takeoverCloudDeletion
    )
END

JOB bootstrapPrivateCloudControlStateForBoundAccount(
  expectedAccountNamespace,
  expectedStoreBindingID,
  expectedStoreGeneration,
  expectedCloudWriteGeneration
)
  // Runs before ordinary content push/pull on launch, reconnect, account return,
  // and any erase-epoch rejection. It uses current system CloudKit
  // authentication and a read-only device-global control query; no active
  // content registration is required.
  ACQUIRE device-global control-bootstrap lease for exact arguments
  accountControlNamespace = stableAccountControlNamespace(
    expectedAccountNamespace
  )
  control = privateCloudControlPlane.fetchAuthenticatedAccountControlBootstrap(
    accountControlNamespace,
    exact old account/store/cloud binding scope,
    include erase barrier/completion, immutable ACK snapshot, this
      installation's exact registration activation/history/ACK/retirement
      receipts, and transition receipts
  )
  REQUIRE response is complete and every fence is compared only inside its
    proven control zone
  IF control.state == open RETURN noControlReconciliationNeeded

  ownedHistory = control.requireCompleteAuthenticatedRegistrationHistoryForInstallation(
    deviceState.stableInstallationControlID
  )
  targetRelevantTuples = deduplicatedUnion(
    ownedHistory.generationsRelevantAtOrBeforeBarrierPublication,
    deviceState/protectedRegistrationOperationLedger
      .pendingOrPrepublicationRetiredTuplesForExactOldBinding(
        accountControlNamespace,
        expectedStoreBindingID/expectedStoreGeneration/expectedCloudWriteGeneration,
        control.barrierPublicationFence
      )
  )
  localDispositions = []
  IF targetRelevantTuples is empty
    localDispositions += authenticatedNoRegistrationEverActive(
      ownedHistory.completeEmptyProof
    )
  FOR tuple IN targetRelevantTuples
    IF control.ackSnapshot requires tuple
      existing = control.fetchExactAckOrRetirementDisposition(tuple)
      IF existing is valid
        localDispositions += existing
      ELSE IF ownedHistory has exact retirement effective after publication
        localDispositions += retirementDispositionForTarget(
          control.ackSnapshot,
          tuple,
          ownedHistory.exactRetirementReceipt
        )
      ELSE
        preserved = deviceState OR protectedRegistrationOperationLedger
          .findExactTupleAndKey(tuple)
        IF preserved exists AND preserved.state == pendingLocal AND
          ownedHistory has activation accepted
          before publication
          adoption = adoptAcceptedActivationForExactTuple(
            accountControlNamespace,
            preserved exact tuple/verifier/handle
          )
          IF adoption is ActiveRegistrationKeyLost
            localDispositions += blockedRequiredDispositionNeedsRecovery(
              tuple,
              exact activation/missing-key receipt
            )
            CONTINUE
          preserved = require exact adopted active tuple/key
        IF preserved has exact usable key and installed/forthcoming remote freeze
          localDispositions += requiredAckDispositionNeedsDelivery(tuple)
        ELSE
          localDispositions += blockedRequiredDispositionNeedsRecovery(
            tuple,
            reason = required snapshot generation is keyless/unreachable and cannot
              be downgraded to generic retirement/not-required
          )
    ELSE IF ownedHistory proves tuple never server-active through publication
      localDispositions += notRequiredNeverActive(tuple, proof)
    ELSE IF ownedHistory has exact retirement effective before publication
      localDispositions += notRequiredPrePublicationRetirement(tuple, receipt)
    ELSE
      FAIL closed; a generation active at publication must appear in AckSnapshot,
        and local-row absence never changes its target-specific disposition

  IF control.state == eraseBarrier
    TRANSACTION
      REQUIRE active binding still exactly matches arguments OR an identical
        remote freeze already owns it
      INSTALL/ADOPT remoteEraseFrozen for exact barrier/binding and quarantine
        every old outbox/pull/token/job before any future content operation
      FOR disposition IN localDispositions
        IF disposition == requiredAckDispositionNeedsDelivery
          CREATE exact scoped ControlAckIntent and independent delivery task using
            the frozen-source/old-work disposition receipt
        ELSE IF disposition == blockedRequiredDispositionNeedsRecovery
          PERSIST exact blocked required-generation evidence and CREATE a device-
            global reviewed registration-recovery task; do not create a fake ACK/
            retirement/not-required disposition
        ELSE
          PERSIST exact authenticated ACK/retirement/not-required disposition;
            never collapse a required generation into generic absence
      CREATE independent device-global erase-completion poll keyed by exact
        account/deletion generation, even when no registration exists
    COMMIT
    WAKE ACK and poll tasks independently
    IF localDispositions contains blockedRequiredDispositionNeedsRecovery
      WAKE registration-recovery task and RETURN RemoteEraseRegistrationRecoveryRequired(
        exact blocked tuples; remote freeze/poll are already durable
      )
    RETURN remoteEraseFrozen

  REQUIRE control.state in [eraseVerified, eraseCancelledToLocalOnly]
  acceptedTerminal = control.requireExactAuthenticatedTerminalTransitionReceipt()
  REQUIRE acceptedTerminal exactly binds the old scope/barrier/
    deletion generation and authoritative retirement/ACK snapshot disposition;
    cancelled outcome additionally proves zero accepted deletion batches and
    retained quarantined cloud payload
  FOR disposition IN localDispositions where
    disposition is requiredAckDispositionNeedsDelivery(tuple)
    REQUIRE control has this exact accepted ACK OR an authenticated effective
      post-publication retirement plus `retirementDispositionForTarget`; otherwise
      keep remote freeze/poll and do not reconcile terminal locally
  localTerminalRegistrationReceipt =
    reconcileLocalRegistrationLineageFromEraseTerminal(
      accountControlNamespace,
      acceptedTerminal,
      localDispositions
    )
  storeCoordinator.atomicCompleteRemoteCloudErase {
    REQUIRE active binding equals exact old scope OR its matching remote freeze;
      a different account/store is never touched
    quarantine/cancel every old-generation outbox, pull, ACK task, token, and
      cloud-derived projection
    unbind retained canonical local data and make it writable local-only
    REQUIRE localTerminalRegistrationReceipt proves exact terminal retirement or
      never-active disposition plus verified key deletion; preserve no old cloud
      authority
    record bootstrap completion so retry is a no-op
  }
  RETURN
    IF control.state == eraseVerified
    THEN RemotePrivateCloudEraseReconciled(localDataRetained = true)
    ELSE RemoteCloudEraseCancelledToLocalOnly(
      localDataRetained = true,
      cloudPayloadRetained = true
    )
END

JOB reconcileRemoteEraseVerified(accountControlNamespace, deletionGeneration)
  ACQUIRE device-global control reconciliation lease
  completionPointer = privateCloudControlPlane.fetchAuthenticatedTerminalEraseOutcome(
    accountControlNamespace,
    deletionGeneration
  )
  completion = privateCloudControlPlane.fetchTransitionReceiptByDeterministicID(
    accountControlNamespace,
    completionPointer.controlZoneID,
    completionPointer.deterministicTerminalOperationID
  )
  REQUIRE completion is the exact authenticated immutable receipt named by the
    pointer; the generation-level lookup alone is not completion authority
  freeze = storeCoordinator.requireRemoteEraseFreeze(
    completion.eraseBarrierDigest,
    deletionGeneration
  )
  REQUIRE completion is durable and either all payload zones are empty in the
    verified generation OR cancellation proves zero accepted deletions and
    retained quarantined cloud payload
  localDispositions = remoteEraseControlLedger.requireExactLocalDispositionSet(
    completion exact target scope
  )
  REQUIRE every relevant locally owned tuple has exactly one authenticated accepted
    ACK, target-specific effective retirement, never-active/not-required receipt, or
    no-registration-ever-active proof; no required generation is collapsed
  localTerminalRegistrationReceipt =
    reconcileLocalRegistrationLineageFromEraseTerminal(
      accountControlNamespace,
      completion,
      localDispositions
    )
  storeCoordinator.atomicCompleteRemoteCloudErase {
    REQUIRE exact frozen account/store/cloud binding and completion fence
    quarantine/cancel every old-generation outbox, pull, ACK task, token, and
      cloud-derived projection
    unbind the retained canonical local store and make it writable local-only;
      preserve its person data because this device was not selected for erase
    REQUIRE localTerminalRegistrationReceipt proves DeviceState adopted every
      exact terminal retirement/not-required disposition before verified key
      deletion; mark the remote freeze reconciled. Any future reviewed cloud join
      creates a new registration/cloud generation and never reuses old tokens/
      epochs
  }
  RETURN
    IF completion.kind == eraseVerified
    THEN RemotePrivateCloudEraseReconciled(localDataRetained = true)
    ELSE RemoteCloudEraseCancelledToLocalOnly(
      localDataRetained = true,
      cloudPayloadRetained = true
    )
END

FUNCTION reconfirmChangedCloudEraseInventory(
  reservationID,
  updatedPreviewID,
  typedConfirmation,
  acknowledgements
)
  reservation = storeOperationLedger.acquirePhaseLease(
    reservationID,
    phase = cloudInventoryReconfirmation
  )
  TRY
    REQUIRE reservation.state == needsCloudInventoryReconfirmation
    preview = erasePreviewStore.requireExactReservationPreview(
      updatedPreviewID,
      reservationID
    )
    REQUIRE preview source freeze/barrier/account/scope digests exactly match
      reservation; it binds mode, exact accepted batch/deleted-set receipts,
      prior full-target/remaining-manifest revisions, and authoritative updated
      remaining counts/dependencies
    REQUIRE privateCloudControlPlane current coordinator lease exactly matches
      reservation owner nonce/fencing token/revision and is renewed by CAS;
      takeover makes this reconfirmation stale
    REQUIRE typedConfirmation exactly matches preview.requiredTypedPhrase
    currentProgress = privateCloudControlPlane
      .fetchAuthenticatedDeterministicEraseBatchAndCheckpointReceipts(
        reservation exact barrier/deletion generation/full owner-token chain,
        expected deterministic batch derivation
      )
    REQUIRE currentProgress exactly matches preview accepted batch/deleted-set
      evidence and ADOPT every response-lost receipt before inventory comparison
    currentRemaining = cloudAdapter.completeInventoryAfterBarrier(
      expectedCoordinatorFencingToken = reservation.currentServerFencingToken,
      ...
    )
    REQUIRE currentRemaining exactly matches preview updated remaining IDs/
      revisions/count/dependency digest
    reconciledFullTarget = disjointUnion(
      currentRemaining,
      currentProgress.exactAcceptedDeletedSetEvidence
    )
    REQUIRE every newly explained full-target member has authenticated evidence it
      was accepted before the barrier/retirement fence and belongs to the original
      frozen account/scope; unrelated post-barrier drift is architecture-blocked
    IF current recovery confirmation no longer covers reconciledFullTarget under
      its typed choice
      MARK needsRecoveryReconfirmation with this same partial/deleted/remaining
        evidence; RETURN cleanupPending without replacing manifest or deleting
    nextRemainingManifest = deterministicVersionedRemainingManifest(
      reconciledFullTarget,
      preserve every exact accepted child/receipt and never rewind deleted set
    )
    storeOperationLedger.compareAndSetUpdatedCloudInventoryAndManifest(
      reservation,
      expected preview prior full-target/manifest/accepted-progress revisions,
      updatedReconciledFullTarget = reconciledFullTarget,
      currentRemainingInventory = currentRemaining,
      exactAcceptedProgress = currentProgress,
      nextRemainingManifest,
      digest(typedConfirmation, acknowledgements)
    )
    MARK cloud deletion active for the same generation and barrier
    RETURN erasePendingReceipt(reservation)
  FINALLY
    storeOperationLedger.releasePhaseLeaseIfOwner(
      reservation,
      cloudInventoryReconfirmation
    )
END

JOB continueDeviceEraseCleanup(reservationID)
  reservation = storeOperationLedger.acquirePhaseLease(
    reservationID,
    phase = deviceCleanupPhase
  )
  TRY
  REQUIRE reservation.deviceResetState in [requested, cleanupPending]
  registration = reservation.adoptedSourceFreeze.preservedOriginRegistration?
  IF registration exists
    IF reservation.scope includes privateICloud
      IF registration lacks durable ACK/effective-retirement or
        not-required-never-active disposition
        KEEP only its operation-scoped nonexportable control signing key and
          opaque handle; mark device cleanupPending and RETURN without claiming
          verification
    ELSE IF reservation.scope == thisDevice
      registrationDisposition = reservation.exactAttachedRetirementOrNotRequiredReceipt
      IF registration.state == pendingLocal
        history = privateCloudControlPlane.fetchAuthenticatedExactRegistrationHistory(
          registration.accountControlNamespace,
          registration.id,
          registration.generation
        )
        IF history has exact activation receipt accepted before the device freeze
          adoption = adoptAcceptedActivationForExactTuple(
            registration.accountControlNamespace,
            registration exact tuple/verifier/opaque handle when preserved
          )
          MATCH adoption.currentDisposition
            active:
              registration = deviceState.requireExactRegistration(
                registration.id/generation,
                registration.accountControlNamespace,
                state = active
              )
            activeRegistrationKeyLost:
              registration = deviceState.requireExactRegistration(
                registration.id/generation,
                registration.accountControlNamespace,
                state = activeRegistrationKeyLost
              )
            retired:
              REQUIRE adoption has the exact authenticated effective retirement
                receipt for this tuple/verifier/policy, accepted after activation
              registration = deviceState.requireExactRegistration(
                registration.id/generation,
                registration.accountControlNamespace,
                state = retired
              )
              registrationDisposition = storeOperationLedger
                .attachExistingExactRegistrationRetirementDisposition(
                  reservation,
                  adoption.activationReceipt,
                  adoption.retirementReceipt,
                  never claim this erase created the retirement
                )
            unknown OR conflicting:
              KEEP exact lineage/key evidence, expose registrationActivationOr
                RetirementStateUnknown, and RETURN cleanupPending
        ELSE IF history complete through the freeze proves this exact ID/
          generation/verifier was never server-active and all its outbox was
          intentionally erased with the frozen device source
          registrationDisposition = storeOperationLedger
            .markControlDispositionNotRequiredNeverActive(reservation, history)
        ELSE
          KEEP its operation-scoped key/opaque handle, expose
            registrationActivationStateUnknown, and RETURN cleanupPending; a
            response-lost activation is never mistaken for never-active
      IF registrationDisposition is absent
        IF current system iCloud account cannot authenticate the exact account
          KEEP only its operation-scoped proof key/opaque handle, expose
            registrationRetirementPending, and RETURN without claiming device
            verification
        retirement =
          MATCH registration.state
            retired:
              history = privateCloudControlPlane
                .fetchAuthenticatedExactRegistrationHistory(registration exact tuple)
              REQUIRE history has the exact effective retirement receipt for this
                verifier/policy; YIELD satisfiedByExistingExactRetirement(history)
            retirementPending:
              originalAttempt = reservation.adoptedSourceFreeze
                .requireOriginalRetirementOperationForTuple(registration)
              outcome = retireDeviceRegistration(
                retirementOperationID = originalAttempt.operationID,
                exact original command/confirmation/work-disposition digest
              )
              IF outcome is still pending
                expose registrationRetirementPending and RETURN cleanupPending
              YIELD outcome
            active:
              exactKey = deviceControlKeyStore.resolveExactNonexportableKey(
                registration.opaqueKeyHandle,
                require public proof == registration.publicControlProof
              )
              IF exactKey is absent
                deviceState.markExactActiveRegistrationKeyLost(
                  registration,
                  immutable missing-key evidence; no replacement
                )
                YIELD retireDeviceRegistration(
                  deterministic child operation ID,
                  registration exact tuple/verifier/policy and frozen old-work receipt,
                  transitionAuthority = typedResolvedPersonSystemRecovery
                )
              ELSE
                YIELD retireDeviceRegistration(
                  retirementOperationID = deterministicChildOperationID(
                    reservation.operationID,
                    "device-registration-retirement",
                    registration.id/generation
                  ),
                  accountControlNamespace = registration.accountControlNamespace,
                  registration exact ID/generation/state/verifier digest,
                  registryPolicyVersion = reservation.registryPolicyVersion,
                  confirmationOrPolicyEvidence =
                    reservation.deviceEraseConfirmationEvidence,
                  exactOriginWorkDispositionReceipt = reservation.adoptedSourceFreeze
                    .exactOldWorkQuarantineReceipt
                )
            activeRegistrationKeyLost:
              REQUIRE resolved DEC-DEVICE-REGISTRY-001 typed person/system recovery
                authority is available for this exact account/tuple; otherwise
                expose RegistrationRecoveryRequired and RETURN cleanupPending
              YIELD retireDeviceRegistration(
                deterministic child operation ID,
                registration exact tuple/verifier/policy and frozen old-work receipt,
                transitionAuthority = typedResolvedPersonSystemRecovery
              )
        registrationDisposition = storeOperationLedger
          .attachExactRetirementReceipt(reservation, retirement)
      IF registrationDisposition is not an authenticated effective retirement
        or exact not-required-never-active receipt
        expose registrationRetirementPending and RETURN without claiming device
          verification
  ELSE
    preservedHistory = reservation.adoptedSourceFreeze
      .completeAuthenticatedInstallationRegistrationHistory
    currentHistory =
      IF preservedHistory is authenticatedEmptyLocalOnlyHistory
      THEN preservedHistory
      ELSE privateCloudControlPlane.fetchAuthenticatedInstallationRegistrationHistory(
        reservation.accountControlNamespace,
        deviceState.stableInstallationControlID
      )
    REQUIRE currentHistory is complete and chains from the preserved preview/
      freeze digest; local tuple absence alone is never a disposition
    IF currentHistory proves no generation was ever active through the freeze
      storeOperationLedger.attachNoRegistrationEverActiveDisposition(
        reservation,
        currentHistory.proof
      )
    ELSE IF currentHistory supplies exact effective retirement for every locally
      owned generation active at/before the freeze
      storeOperationLedger.attachRecoveredTerminalRetirementDispositions(
        reservation,
        currentHistory.retirementReceipts
      )
    ELSE
      REQUIRE resolved DEC-DEVICE-REGISTRY-001 recovery authority explicitly
        permits retirement of each exact active/lost-key generation; otherwise
        expose RegistrationRecoveryRequired and RETURN cleanupPending
      FOR activeLostKeyGeneration IN currentHistory.activeOwnedGenerations
        retirement = retireDeviceRegistration(
          deterministic child operation ID,
          exact account/ID/generation/verifier/policy and frozen old-work evidence,
          transitionAuthority = typedResolvedPersonSystemRecovery
        )
        REQUIRE retirement authenticated and effective; attach exact receipt
      REQUIRE every active-at-freeze generation now has an exact effective
        retirement disposition before device payload deletion or verification
  IF reservation.immutableLocalDeletionManifest is absent
    localManifest = deletionPlanner.planDeviceEraseChildren(
      reservation.adoptedSourceFreeze.immutableLocalInventory,
      reservation.boundDeviceEraseQuarantinePolicy,
      exact owner/store generations and credential/system projection scopes,
      deterministic child IDs and expected counts,
      IF bounded quarantine selected THEN include its exact encrypted quarantine
        as a final child blocked until quarantinePurgeAuthorized receipt
    )
    storeOperationLedger.attachImmutableLocalDeletionManifestIfAbsent(
      reservation,
      localManifest exact full source/count/policy digest
    )
  REQUIRE manifest exactly covers frozen local inventory and selected policy;
    accepted child receipts can only subtract deterministic children
  IF reservation has no deviceIrreversibleWorkStartedReceipt
    recoveryHold = acquireEraseRecoverySurvivalHoldBeforeIrreversibleScope(
      reservation,
      thisDevice
    )
    IF recoveryHold == blockedBeforeIrreversibleWork RETURN cleanupPending
    storeOperationLedger.attachDeviceIrreversibleWorkStartedReceipt(
      reservation,
      exact recovery hold/explicit-no-recovery receipt,
      current recovery confirmation revision/digest,
      immutable local deletion manifest counts/digest
    )
  FOR child IN reservation.immutableLocalDeletionManifest.remainingChildren
    IF child.kind == boundedEncryptedRecoveryQuarantinePurge
      AND reservation has no exact quarantinePurgeAuthorized receipt
      IF reservation has exact quarantineLostOrCorruptNotRecovered disposition
        REQUIRE its signed damage acknowledgement, owner-lineage evidence, and
          verified artifact/key/fragment absence receipt exactly satisfy this child
        storeOperationLedger.markManifestChildSatisfiedByQuarantineDamageDisposition(
          reservation,
          child,
          preserve truthful terminal disclosure that recovery was lost/corrupt and
            not recovered; never label it person-authorized purge
        )
        CONTINUE
      ELSE
        MARK deviceEraseRecoveryPending with quarantine ID/bytes/horizon, after
          requiring every earlier non-quarantine child receipt is verified; RETURN.
          Only encrypted quarantine/key and protected operation evidence remain,
          and elapsed time/partial cleanup never calls the scope verified
    IF child.kind == boundedEncryptedRecoveryQuarantinePurge AND
      reservation has exact quarantinePurgeAuthorized receipt
      ownerTargets = restoreCoordinator
        .inspectEveryClaimedAndUnclaimedOwnerTargetForRecoveryPlan(
          reservation.id,
          deterministic target plan identity
        )
      IF any ownerTarget is complete/valid
        RETURN RecoveryTargetAvailableRequireResume; do not purge the last recovery
          artifact or claim device verification
      REQUIRE authorization's signed preview exactly lists every incomplete/corrupt
        owner target revision/path/digest
      DELETE and verify only those listed owner-scoped target files/checkpoints and
        persist their disposition before deleting the quarantine artifact/key
    recoveryEvidence = requireEraseRecoveryEvidenceBeforeNextDestructiveChild(
      reservation,
      thisDevice,
      exact accepted filesystem/database child receipts plus immutable remaining
        local deletion manifest
    )
    IF recoveryEvidence == blockedRecoveryEvidence RETURN cleanupPending
    DELETE and verify this exact idempotent child, then persist its owner/scope/
      generation/count receipt before considering the next child. Children cover
      all app-owned local stores/files according to the bound quarantine policy,
      notification requests, approved App Group projections/widgets when present, Spotlight,
      downloads, caches, and exact owner/generation-scoped ordinary integration/
      import/private-feed Keychain bindings and—only after its disposition—the
      preserved device-control signing key
  terminalDeviceRecoveryEvidence =
    requireEraseRecoveryEvidenceBeforeNextDestructiveChild(
      reservation,
      thisDevice,
      exact all accepted local child receipts plus empty remaining manifest
    )
  IF terminalDeviceRecoveryEvidence == blockedRecoveryEvidence
    RETURN cleanupPending
  FOR a combined erase whose cloud phase still owns a coordinator lease, preserve
    only that operation-scoped nonexportable lease key in the protected
    coordinator until cloud verified/cancel/takeover loss, and list its handle in
    this receipt
  REQUIRE no prior canonical store or disallowed quarantine remains
  REQUIRE all cleanup receipts reconcile exact planned counts
  receipt = DeviceEraseVerified(
    reservationID,
    freshUnboundStoreBinding,
    exactDeletedCounts,
    remainingCloudContinuationControlKeyHandles = exact coordinator lease key
      only when combined cloud scope is still pending,
    verifiedAt = clock.now
  )
  storeOperationLedger.prepareTerminalReceipt(reservation, receipt)
  REQUIRE no app-owned credential capable of authorizing content read/deletion
    or general control proof remains. The sole permitted temporary exception is
    the receipt-listed scope/generation/fencing-bound coordinator lease key for a
    selected cloud phase; it cannot read content or authorize outside that erase.
    The nonsecret protected store-operation reservation/receipt also remains
  storeOperationLedger.markDeviceVerified(reservation, receipt)
  recoveryPointLedger.releaseSurvivalHoldAfterVerifiedEraseScope(
    reservation.deviceIrreversibleWorkStartedReceipt.recoveryHold?
  )
  compositeOutcome = tryFinalizeCompositeAccountEraseOutcome(reservation)
  IF reservation.scope == thisDevice
    KEEP fresh store cloud-unbound after verification; disclose that private
      iCloud data still exists and offer the separate explicit
      `clearLocalAndRedownload`/rebind action. Never silently repopulate immediately
      after true erase. That separate command is available only when private cloud
      remains unchanged/verified and is never a branch of combined cloud erase
  FINALLY
    storeOperationLedger.releasePhaseLeaseIfOwner(
      reservation,
      deviceCleanupPhase
    )
END
```

Device erase and private-iCloud erase are independent scopes. Neither is a
shortcut for deleting Trakt history; external destructive propagation requires
its own preview and consent.

## Background work

### `PS-JOB-001` — Run a resumable job

```text
FUNCTION runJob(jobID, workerID)
  IF platformDataProtection.protectedDataAvailable == false
    REGISTER one system wake for protected-data availability keyed by jobID
    RETURN deferredProtectedDataUnavailable(
      attemptIncremented = false,
      jobStoreRead = false,
      checkpointWritten = false
    )
  job = jobStore.acquireLease(jobID, workerID, leaseDuration)
  IF lease unavailable RETURN

  TRY
    REQUIRE job.bindingScope is exactly one of:
      accountStore(
        accountNamespace,
        storeBindingID,
        storeGeneration
      )
      deviceGlobal(whitelistedKind)
    IF job.bindingScope is accountStore
      REQUIRE storeCoordinator.activeBinding() matches all binding fields
    WHILE budget remains
      IF platformDataProtection.protectedDataAvailable == false
        STOP before loading the next page or touching Keychain/canonical data;
          register availability wake and let the current lease expire without
          attempt/failure/success mutation
      IF job.bindingScope is accountStore
        REQUIRE storeCoordinator.activeBinding() matches all binding fields
      page = load next durable checkpoint
      outcome = process page idempotently
      TRANSACTION
        IF job.bindingScope is accountStore
          REQUIRE storeCoordinator.activeBinding() matches all binding fields
        save checkpoint and counters atomically
      COMMIT
      renew lease
      IF no more pages
        mark succeeded with reconciled counts
        RETURN
    reschedule soon
  CATCH protected data became unavailable
    do not classify as retryable/terminal, increment attempts, infer empty data,
      checkpoint, or report success; close handles and rely on the last durable
      checkpoint plus lease expiry/on-availability wake
  CATCH retryable error
    attempts += 1
    schedule exponential backoff with jitter and provider retry-after
  CATCH terminal error
    mark needsAttention with recovery action
  CATCH account/store binding changed
    mark quarantinedForPriorStore without processing another page; only an
      explicit reviewed rebind may create new work for the active store
  FINALLY
    release lease if still owner
END
```

No background job reports success without durable result counts.

## Export, backup, and restore

```text
RecoveryPointCapability =
  losslessRestorable | interoperableLossyImport | diagnosticOnly

FUNCTION revalidateRecoveryPoint(
  recoveryPointID,
  purpose,
  expectedSourceCoverage?,
  transientUnlockSession?
)
  point = recoveryPointLedger.require(recoveryPointID)
  REQUIRE point.capability is exactly one RecoveryPointCapability
  artifact = destination.reopenExact(point.safeBookmark, point.digest)
  IF artifact unavailable
    RETURN unavailable without changing its claimed capability to success
  VERIFY artifact bytes and authenticated manifest digest equal point receipt
  protection = backupProtection.openForVerification(
    artifact,
    transientUnlockSession,
    neverPersistUnlockMaterial = true
  )
  decryptable = protection.success
  compatibility = restoreAdapter.inspectExactFormatAndSchema(
    artifact,
    no canonical write
  )
  reconciliation = restoreVerifier.streamValidate(
    artifact,
    exact manifest/entity/event/relationship/attachment/quarantine/tombstone counts,
    fullSourceCountDigest = point.fullSourceCountDigest,
    no canonical write
  )
  result = RecoveryPointRevalidation(
    point.id,
    point.capability,
    available = true,
    decryptable,
    compatible = compatibility.supportedForLosslessRestore,
    fullCountReconciled = reconciliation.fullSourceCountsAndRelationshipsMatch,
    sourceCoverage = reconciliation.sourceCoverage,
    destinationSurvivalScope = destination.currentSurvivalScope,
    verifiedAt = clock.now
  )
  IF purpose == strictEraseRecovery
    REQUIRE point.capability == losslessRestorable
    REQUIRE result available/decryptable/compatible/fullCountReconciled
    REQUIRE result.sourceCoverage exactly covers expectedSourceCoverage
    REQUIRE destination survives the selected erase scope and can accept a
      reservation-owned survival hold through terminal verification
  RETURN result
END
```

A portable CSV/JSON export records `interoperableLossyImport`; a separately
confirmed diagnostic bundle records `diagnosticOnly`. Only the versioned
lossless backup/compatible quarantine-recovery format can record
`losslessRestorable`, and only after the full verifier succeeds.

### `PS-EXPORT-001` — Create a portable export

```text
FUNCTION exportPortableData(destination, envelope)
  preflight = reserveCommandPreflight(envelope)
  IF preflight is Failure RETURN preflight
  IF preflight is committed
    RETURN recoveryPointLedger.revalidateOrExplainMissing(preflight.result)
  envelope = preflight.reservedEnvelope
  reservation = storeOperationLedger.reserveOrLoad(
    kind = portableExport,
    operationID = envelope.operationID,
    commandDigest = envelope.commandDigest,
    accountNamespace = envelope.accountNamespace,
    storeBindingID = envelope.storeBindingID,
    storeGeneration = envelope.storeGeneration,
    destinationIdentity = destination.safeStableIdentity
  )
  protectedTemp = none
  published = false

  TRY
    existingPublication = destination.findVerifiedPublicationSidecar(
      operationID = envelope.operationID,
      commandDigest = envelope.commandDigest
    )
    IF existingPublication exists
      storeOperationLedger.adoptVerifiedPublication(reservation, existingPublication)
    ELSE
      snapshot = repository.beginConsistentRead(
        envelope.accountNamespace,
        envelope.storeBindingID,
        envelope.storeGeneration
      )
      protectedTemp = protectedTemporaryArchive(owner = reservation.id)
      files = render versioned UTF-8 CSV/JSON documents from:
        content/relations, external IDs, user overrides, LibraryItems,
        Pile/list groups/lists/entries/Smart rules, tags, categories,
        custom field definitions/values,
        tracking configurations/sessions/progress/checkpoints/completions/journals,
        LogEvents, ratings, private notes,
        podcast shows/episodes/subscriptions/queues/playlists/playback state,
        Planner entries/reminders/trips/itineraries/BudgetScenarios/expenses,
        user-owned policy-allowed attachments,
        normalized import rows/decisions/mutation provenance, source-safe
          checksums, adapter/schema versions, and redaction manifests,
        tombstones, open conflict/repair records, portable settings/themes,
        external account links/cursors/safe operation receipts without credentials
      INCLUDE a human-readable `relationship-quarantine-summary.json` containing
        exact evidence counts by reason/retention state, stable redacted evidence
        IDs, record/dependency-edge counts, source-safe account/store/resource
        hashes, repair/review status, and signed review-receipt digests
      OMIT raw `RelationshipQuarantineEvidence` record bytes from ordinary portable
        export and name every omission/count/digest in the manifest. Include exact
        raw bytes only under a separately confirmed diagnostic-export policy whose
        preview discloses sensitivity, destination protection, and retention; this
        never turns evidence into canonical content or an importable mutation
      INCLUDE only event scopes canonicalSyncable or policy-allowed canonicalLocal
      SERIALIZE tombstones through a portable projection that excludes every
        registration ID/generation, ACK/retirement vector, control-proof value,
        and device-policy receipt; retain only entity identity, deletion
        generation/state, trusted deletion time, and retention horizon
      OMIT original/raw import artifact bytes by default, especially any source
        that required credential partitioning; disclose omission and export safe
        normalized/provenance evidence instead
      PRESERVE exact canonical string values in JSON
      FOR each CSV cell beginning with = + - @ tab or carriage-return
        WRITE a nonexecuting display prefix plus original value
        RECORD (file, stableRowID, fieldKey, escapeVersion, originalDigest)
          in formula-escape-ledger.json
      DOCUMENT inverse import:
        strip exactly one versioned prefix only for a ledger-listed cell whose
        decoded value matches originalDigest; never heuristically strip user text
      WRITE ISO 8601 with timezone for instants and ISO local dates for date-only
      INCLUDE README, schema dictionary, formula escape rules, exact counts,
        omission report, source binding hash, and per-file checksums
      EXCLUDE and disclose every deviceOperational entity/event, original
        secret-bearing artifact, OAuth/private-feed credential or opaque Keychain
        reference, downloaded podcast audio, provider/cache payload not portable
        under policy, transient diagnostic, timer, notification receipt, local
        lease, download job, and device-only scheduling receipt
      STREAM archive creation with bounded paths and no ambiguous entry names
      VERIFY protectedTemp by reopening, schema-validating, and recounting
      storeOperationLedger.renewLease(reservation)
      publication = destination.atomicPublishAndFsync(
        protectedTemp,
        deterministicName = exportName(envelope.operationID),
        sidecar = signedSafePublicationReceipt(
          envelope.operationID,
          envelope.commandDigest,
          archiveDigest,
          exactCounts
        ),
        neverOverwriteDifferentDigest = true
      )
      published = true
      storeOperationLedger.markPublished(reservation, publication)

    result = executeCommand(envelope) {
      publication = storeOperationLedger.requireVerifiedPublication(reservation)
      recoveryPoint = RecoveryPoint(
        deterministicDeviceReceiptID(envelope.operationID, "export"),
        kind = portableExport,
        capability = interoperableLossyImport,
        digest = publication.digest,
        sourceAccountNamespaceHash = stableAccountNamespaceHash(
          envelope.accountNamespace
        ),
        sourceStoreBindingDigest = hash(envelope.storeBindingID),
        sourceStoreGeneration = envelope.storeGeneration,
        destinationAvailability = publication.safeBookmark,
        exactCounts = publication.exactCounts,
        fullSourceCountDigest = noneBecauseDocumentedOmissionsMakeThisLossy,
        availability = verifiedAtPublication,
        decryptability = notApplicableOrVerifiedForExportProtection,
        compatibility = supportedVersionedImportOnly,
        countReconciliation = exportedSubsetReconciledNotFullSource,
        verifiedAt = clock.now,
        survivalScope = destination.survivalScope
      )
      RETURN ExportReceipt(recoveryPoint.id, publication.digest), [], []
    }
    IF result is Success
      recoveryPointLedger.reconcileVerifiedExport(
        result,
        storeOperationLedger.requireVerifiedPublication(reservation)
      )
    RETURN result
  CATCH error
    failure = classify(error)
    storeOperationLedger.markFailedIfLeaseOwner(reservation, failure)
    operationLedger.recordFailedAttemptIfLeaseOwner(
      envelope.preflightReservation,
      failure,
      inSeparateOperationalTransaction = true
    )
    RETURN Failure(failure)
  FINALLY
    DESTROY protectedTemp and any plaintext fragments owned by reservation
    IF published == false
      destination.deleteIncompletePublicationOwnedBy(reservation.id)
    storeOperationLedger.releaseLeaseIfOwner(reservation)
END
```

### `PS-BACKUP-001` — Create a lossless backup

```text
FUNCTION projectPortablePendingSyncReceipt(
  outboxEntry,
  syncOperation,
  acceptanceEvidence,
  verifiedShadowEvidence,
  consistentSnapshot
)
  REQUIRE outboxEntry and every present optional input come from one consistent
    snapshot and bind the same destination, semantic key, desired digest,
    dependencies, account namespace, store binding/generation, cloud generation,
    and target/base revision
  acceptanceEvidence.requireNoNonmatchingOrContradictoryRecord()
  verifiedShadowEvidence.requireNoNonmatchingOrContradictoryRecord()
  accepted = acceptanceEvidence.exactAuthenticatedReceiptOrNone()
  verified = verifiedShadowEvidence.exactCurrentDesiredValueOrNone()

  IF outboxEntry.state in [cancelled, superseded]
    REQUIRE accepted is none AND verified is none
    REQUIRE syncOperation is none OR
      syncOperation.phase in [cancelled, superseded]
    RETURN omitted(reason = outboxEntry.state)
  IF outboxEntry.state == blockedConflict OR syncOperation?.phase == blockedConflict
    REQUIRE verified is none
    REQUIRE exact conflict evidence matches the desired digest/base
    IF accepted exists
      REQUIRE conflict evidence causally follows that exact acceptance receipt
    RETURN blockedConflict(safe conflict/dependency/acceptance evidence)

  IF verified exists
    REQUIRE syncOperation exists
    REQUIRE syncOperation.phase == verified
    REQUIRE outboxEntry.state == succeeded
    RETURN verified(safe base/shadow digest; no runnable delivery)
  IF accepted exists
    REQUIRE syncOperation exists
    REQUIRE syncOperation.phase in [acceptedAwaitingVerification, verifying]
    RETURN acceptedVerificationPending(safe acceptance digest)

  IF syncOperation is none
    REQUIRE outboxEntry.state == pending
    RETURN pending(no lease/attempt/timer; never attempted; remote state unknown)

  REQUIRE syncOperation.phase in [
    queued,
    submitting,
    retryableFailure
  ]
  REQUIRE outboxEntry.state in [
    pending,
    leased,
    delivering,
    retryableFailure
  ]
  RETURN pending(no lease/attempt/timer; remote state unknown)

  // Every other combination—including succeeded/verified without exact evidence,
  // terminal state with accepted/verified evidence, phase/receipt mismatch, or
  // evidence from another target/generation—fails as corruption, not fallback.
END

FUNCTION createBackup(reason, destination, envelope)
  preflight = reserveCommandPreflight(envelope)
  IF preflight is Failure RETURN preflight
  IF preflight is committed
    RETURN recoveryPointLedger.revalidateOrExplainMissing(preflight.result)
  envelope = preflight.reservedEnvelope
  reservation = storeOperationLedger.reserveOrLoad(
    kind = backup,
    operationID = envelope.operationID,
    commandDigest = envelope.commandDigest,
    accountNamespace = envelope.accountNamespace,
    storeBindingID = envelope.storeBindingID,
    storeGeneration = envelope.storeGeneration,
    destinationIdentity = destination.safeStableIdentity
  )
  plaintextTemp = none
  protectedTemp = none
  published = false

  TRY
    existingPublication = destination.findVerifiedPublicationSidecar(
      envelope.operationID,
      envelope.commandDigest
    )
    IF existingPublication exists
      storeOperationLedger.adoptVerifiedPublication(reservation, existingPublication)
    ELSE
      snapshot = repository.beginConsistentRead(
        envelope.accountNamespace,
        envelope.storeBindingID,
        envelope.storeGeneration
      )
      pendingSyncReceipts = snapshot.outboxEntries.map { entry IN
        projectPortablePendingSyncReceipt(
          entry,
          snapshot.syncOperationFor(entry),
          snapshot.acceptanceEvidenceFor(entry),
          snapshot.verifiedShadowEvidenceFor(entry),
          snapshot
        )
      }.excludingOmitted()
      plaintextTemp = protectedTemporaryArchive(owner = reservation.id)
      manifest = BackupManifest(
        formatVersion,
        schemaVersion,
        appVersion,
        sourceAccountNamespaceHash = stableAccountNamespaceHash(
          envelope.accountNamespace
        ),
        sourceStoreBindingDigest = hash(envelope.storeBindingID),
        sourceStoreGeneration = envelope.storeGeneration,
        createdAt = clock.now,
        consistencyState = snapshot.watermark,
        pendingSyncReceiptCountsByDestinationAndState,
        omittedPendingSyncReceiptCountsByReason,
        entityAndEventCountsByScope,
        compatibilityRange,
        assetPolicy,
        importArtifactPolicy,
        portableProtectionMode = resolved DEC-BACKUP-001 policy,
        cryptographicParameters?,
        keyRecoveryDisclosure,
        relationshipQuarantineEvidenceCountsAndDigest
      )
      INCLUDE all user-authored canonical data, aliases, custom fields,
        tombstones, Planner data, settings, user assets, and only event scopes
        canonicalSyncable or policy-allowed canonicalLocal
      REQUIRE every included tombstone uses the same portable projection as
        export and contains no per-device control/ACK/retirement field; restore
        treats it as an anti-resurrection generation and never recreates a
        DeviceRegistration, ControlAckIntent, or ControlAcknowledgement
      INCLUDE the authenticated policy-safe pendingSyncReceipts projection of
        canonical delivery meaning:
          destination, semantic operation/idempotency key, event or canonical
          payload reference, immutable payload digest, semantic dependencies,
          pending | acceptedVerificationPending | verified | blockedConflict,
          safe acceptance/verification digest when available, source account hash, source
          store-binding digest/generation, and source cloud generation
      INCLUDE policy-allowed ProviderShadow/base/cursor evidence required to
        verify before retry; never include a token or raw provider payload
      REQUIRE pendingSyncReceiptCounts equal included safe receipts plus exact
        omitted counts/reasons; a standalone pending count is insufficient
      INCLUDE an ImportArtifact only when its immutable backupPolicy explicitly
        permits the policy-safe partitioned bytes; otherwise include source-safe
        digest, adapter/schema version, normalized rows, decisions, provenance,
        and redaction/omission manifest, never original credential-bearing bytes
      INCLUDE every canonical-local `RelationshipQuarantineEvidence` object
        losslessly: exact invalid record bytes and byte digests, record revisions/
        server fences, dependency edges, source account/store/cloud/resource hashes,
        reason/repair evidence, signed review/operation receipt, retention state,
        and per-evidence/per-reason exact counts. It remains isolated evidence—not a
        canonical entity, delete, outbox intent, or automatic merge candidate
      EXCLUDE every deviceOperational entity/event, OAuth/private-feed token or
        opaque handles to protected storage, signed/capability locators,
        provider caches that can be refetched, diagnostics, local ledgers for
        operations and authentication material, download audio/jobs, timers,
        notification/system receipts, delivery leases,
        attempt counters, retry timers, worker IDs, and source file/store refs
      HASH every entry and authenticate the manifest according to the selected
        protection policy; unkeyed checksums are integrity/error detection,
        never a claim of trusted origin
      VERIFY plaintextTemp internally before protection
      protectedTemp = backupProtection.apply(
        plaintextTemp,
        resolvedProtectionPolicy,
        owner = reservation.id
      )
      DESTROY plaintextTemp immediately after protected output verifies
      REOPEN protectedTemp in verification mode and compare schema,
        counts, relationships, event scopes, PendingSyncReceipt reconciliation,
        RelationshipQuarantineEvidence bytes/digests/edges/review receipts/retention
        counts, and checksums
      storeOperationLedger.renewLease(reservation)
      publication = destination.atomicPublishAndFsync(
        protectedTemp,
        deterministicName = backupName(envelope.operationID),
        sidecar = signedSafePublicationReceipt(
          envelope.operationID,
          envelope.commandDigest,
          backupDigest,
          manifest.entityAndEventCountsByScope,
          capability = losslessRestorable,
          fullSourceCountDigest = digest(
            manifest.entityAndEventCountsByScope,
            manifest.relationshipQuarantineEvidenceCountsAndDigest,
            manifest.pendingSyncReceiptCountsByDestinationAndState,
            snapshot.watermark
          ),
          compatibilityRange = manifest.compatibilityRange,
          fullVerificationReceipt = digest(
            schema/counts/relationships/event scopes/pending receipts/
              quarantine evidence/checksums
          )
        ),
        neverOverwriteDifferentDigest = true
      )
      published = true
      storeOperationLedger.markPublished(reservation, publication)

    result = executeCommand(envelope) {
      publication = storeOperationLedger.requireVerifiedPublication(reservation)
      receipt = BackupReceipt(
        recoveryPointID = deterministicDeviceReceiptID(
          envelope.operationID,
          "backup"
        ),
        capability = losslessRestorable,
        digest = publication.digest,
        sourceAccountNamespaceHash = stableAccountNamespaceHash(
          envelope.accountNamespace
        ),
        sourceStoreBindingDigest = hash(envelope.storeBindingID),
        sourceStoreGeneration = envelope.storeGeneration,
        exactCounts = publication.exactCounts,
        fullSourceCountDigest = publication.fullSourceCountDigest,
        availability = verifiedAtPublication,
        decryptability = verifiedWithTransientProtectionSession,
        compatibility = publication.compatibilityRange includes this restore engine,
        countReconciliation = publication.fullVerificationReceipt proves
          fullSourceCountsAndRelationshipsMatch,
        verifiedAt = clock.now,
        survivalScope = destination.survivalScope
      )
      RETURN receipt, [], []
    }
    IF result is Success
      recoveryPointLedger.reconcileVerifiedBackup(
        result,
        storeOperationLedger.requireVerifiedPublication(reservation)
      )
    RETURN result
  CATCH error
    failure = classify(error)
    storeOperationLedger.markFailedIfLeaseOwner(reservation, failure)
    operationLedger.recordFailedAttemptIfLeaseOwner(
      envelope.preflightReservation,
      failure,
      inSeparateOperationalTransaction = true
    )
    RETURN Failure(failure)
  FINALLY
    DESTROY plaintextTemp, protectedTemp, unlock material, and fragments owned
      by reservation that are not the atomically published destination file
    IF published == false
      destination.deleteIncompletePublicationOwnedBy(reservation.id)
    storeOperationLedger.releaseLeaseIfOwner(reservation)
END
```

### `PS-BACKUP-SCHEDULE-001` — Reconcile best-effort backup automation

```text
FUNCTION reconcileBackupAutomation(now, trigger)
  policy = settings.resolvedBackupSchedule(DEC-BACKUP-SCHEDULE-001)
  IF policy.manualOnly RETURN no scheduled work
  binding = storeCoordinator.activeBinding()

  latest = recoveryPointLedger.latestVerified(
    kind = backup,
    capability = losslessRestorable,
    destination = policy.destination,
    sourceAccountNamespaceHash = stableAccountNamespaceHash(
      binding.accountNamespace
    ),
    sourceStoreBindingDigest = hash(binding.id),
    sourceStoreGeneration = binding.generation,
    requireCurrentlyAvailable = true,
    requireLatestRevalidation = [decryptable, compatible, fullCountReconciled]
  )
  due = backupCalendar.isDue(latest?.createdAt, now, policy.cadence)
  IF due == false RETURN upToDate(latest)

  operationEnvelope = stableScheduledOperationEnvelope(
    childKey = hash(
      "scheduled-backup",
      policy.generation,
      dueWindow(now),
      binding.id,
      binding.generation
    ),
    accountNamespace = binding.accountNamespace,
    storeBindingID = binding.id,
    storeGeneration = binding.generation,
    commandDigest = digest(
      "createBackup",
      policy.destination.safeStableIdentity,
      policy.generation,
      dueWindow(now)
    )
  )
  job = backgroundJobs.enqueueIfAbsent(
    key = operationEnvelope.idempotencyKey,
    constraints = [protectedDataAvailable, sufficientStorage],
    bindingScope = accountStore(
      binding.accountNamespace,
      binding.id,
      binding.generation
    ),
    payload = CreateAndVerifyBackup(
      reason = scheduled(policy.generation, dueWindow(now)),
      destination = policy.destination,
      operationEnvelope
    )
  )
  MARK status as requested, never guaranteed

  ON verified backup receipt
    APPLY retention only to verified older files
    REQUIRE at least policy.minimumVerifiedRecoveryPoints remain
    IF destination cleanup fails
      report needsAttention without deleting the new verified receipt

  ON missed background opportunity, low storage, or destination unavailable
    KEEP prior verified backup
    show last success, requested window, and manual recovery action
END

FUNCTION previewVerifiedRecoveryPointRetentionCleanup(policyGeneration, envelope)
  reservation = storeOperationLedger.reserveOrLoad(
    kind = recoveryPointRetentionCleanupPreview,
    operationID/envelope binding and command digest,
    policyGeneration
  )
  ACQUIRE fenced read lease for the exact RecoveryPoint ledger/destination scope
  snapshot = recoveryPointLedger.beginConsistentRead(
    exact account namespace, source binding/generation, destination, policyGeneration
  )
  protected = disjointUnion(
    latest verified point required by minimum-retention policy for every applicable
      source generation,
    current/pre-restore/rollback point,
    every point held by purge/erase/restore or another live StoreOperationReservation,
    every point named by an unresolved recovery confirmation, signed preview,
      publication-adoption task, or legal/user pin
  )
  eligible = snapshot.verifiedOlderPoints
    .filter(exact deterministic age/count/destination policy)
    .excluding(protected)
    .sortedBy(createdAt, stableRecoveryPointID)
    .takeAtMost(policy.maxFilesPerCleanup, policy.maxBytesPerCleanup)
  REQUIRE removing eligible still leaves policy.minimumVerifiedRecoveryPoints and
    never selects the current/latest or otherwise protected point
  preview = signOperationalPreview(
    reservation/policy/binding/destination/snapshot revision,
    protected set digest and reasons,
    eligible exact point IDs/publication operation IDs/safe bookmarks/file+sidecar
      digests/bytes/counts and deterministic selection proof,
    bounded maximum files/bytes, required confirmation, issuedAt, expiresAt
  )
  PERSIST preview and RETURN it
END

FUNCTION commitVerifiedRecoveryPointRetentionCleanup(
  previewID,
  confirmation,
  envelope
)
  reservation = storeOperationLedger.reserveOrLoad(
    kind = recoveryPointRetentionCleanupCommit,
    operationID/envelope binding and command digest,
    previewID/confirmation digest
  )
  IF reservation is terminal RETURN exact prior receipt
  ACQUIRE renewable lease with monotonic fencing token
  preview = require bound preview OR require fresh signed preview and bind once
  RECOMPUTE one consistent RecoveryPoint/protection snapshot
  REQUIRE policy/binding/destination, protected-set digest, eligible exact set/order,
    minimum remaining count, and bounded file/byte totals still match; otherwise
    delete nothing new and require a fresh preview
  IF eligible is empty
    noOp = immutable VerifiedRetentionCleanupNoOpReceipt(
      reservation/preview/policy/binding/destination/protection snapshot digest,
      deletedCount = 0,
      deletedBytes = 0
    )
    PERSIST noOp as the reservation's terminal receipt
    RETURN noOp
  FOR point IN eligible in deterministic order
    childID = deterministicChildOperationID(
      reservation.operationID,
      "recovery-point-retention-delete",
      point.id,
      point.publicationDigest
    )
    child = storeOperationLedger.loadRetentionDeletionChild(childID)
    IF child has terminal deletion receipt
      REQUIRE exact point/destination/file+sidecar digest and independently verify
        both paths absent; CONTINUE
    REQUIRE current operation lease/fence and point remains unprotected
    IF child has no prepared intent
      REQUIRE exact published file/sidecar match safe bookmarks and digests and no
        replacement/unowned file occupies either path
      PERSIST prepared exact child deletion intent before filesystem mutation
      child = reload prepared intent
    REQUIRE child.preparedIntent exactly binds reservation/preview, its immutable
      creation fencing token, point/publication, both safe paths/digests, and
      expected byte count
    IF child.preparedIntent.creationFencingToken < reservation.fencingToken
      REQUIRE storeOperationLedger proves the prior lease expired and this exact
        reservation takeover owns the next monotonic fencing token
      CAS-ATTACH PreparedRetentionDeletionAdoptionReceipt(
        childID,
        immutable prepared-intent digest,
        prior owner/token,
        current owner/token,
        validated paths/protection snapshot revision
      ) without rewriting the prepared intent
    ELSE
      REQUIRE child.preparedIntent.creationFencingToken == reservation.fencingToken
    REQUIRE the prepared intent is now owned for continuation by the current
      fencing token; any stale/lower-token worker cannot inspect-to-mutate,
      delete, attach absence, or checkpoint
    pathState = independently inspect both prepared file and sidecar paths
    REQUIRE every present path still contains the exact owned bytes/digest
    REQUIRE every absent path is truly absent at its prepared safe path; a
      replacement, moved/unowned file, symlink/path change, or indeterminate
      security-scoped destination fails closed
    FOR remainingPath IN pathState.presentExact in deterministic [file, sidecar] order
      REQUIRE current lease/fence and point remains unprotected immediately before unlink
      DELETE only remainingPath
      fsync its containing directory
      // Crash after either unlink is adopted by the same prepared intent on retry.
    VERIFY both prepared paths absent
    PERSIST deterministic absence/deletion receipt against the prepared intent
    CHECKPOINT exact deleted count/bytes/receipt chain under current fence
  VERIFY every selected child is absent, every protected/current point remains exact,
    and minimum verified points remain
  MARK terminal with immutable bounded cleanup receipt and exact deleted/skipped counts
  // Cancel before the first prepared child is a no-op. After any child deletion,
  // stop means pause/resume this same reservation; it never pretends to roll back.
  RETURN cleanup receipt
END
```

iOS background scheduling is an opportunity, not a timer guarantee. The UI
reports last verified success and never equates a submitted background request
with a completed backup.

```text
ON launch and periodically for store-operation publications
  FOR each verified final export/backup publication sidecar owned by a committed
    or recoverable StoreOperationReservation
    adopt the exact digest and reconcile its deterministic RecoveryPoint when
      the post-command ledger write was interrupted
  FOR each committed receipt whose destination file is missing or digest changed
    mark RecoveryPoint unavailable/invalid without silently recreating or
      overwriting the destination; a new export/backup requires a new command
  DESTROY expired unclaimed temporary/plaintext/protected artifacts only when
    ownership and final-publication checks prove no committed file references them
END
```

### `PS-RESTORE-001` — Dry-run then restore

```text
FUNCTION reconcileRestoredPendingSyncReceipts(
  restoredReceipts,
  sourceAccountCompatibility,
  targetPlan,
  targetOriginRegistration
)
  IF sourceAccountCompatibility != sameAccount
    STRIP every source cloud/provider delivery receipt and return no automatic
      push; reviewed seed requires later explicit connection/seed review
  FOR receipt IN restoredReceipts
    REQUIRE receipt source account hash, store-binding digest/generation, and
      cloud generation exactly match the authenticated manifest
    REQUIRE every semantic dependency is present in the restored canonical graph
      or retained as an inspectable blocked dependency
    MATCH receipt.state
      verified:
        retain verified base evidence; enqueue no delivery
      acceptedVerificationPending:
        enqueue verify-remote-first work with the same semantic key; never push
          blindly after restore
      pending:
        treat source delivery as remoteUnknown because attempt/lease counters
          were intentionally excluded; enqueue verify-remote-first work with the
          same semantic key and immutable desired digest, and push only after a
          current remote read proves the effect absent
      blockedConflict:
        retain inspectable blocked state; require conflict repair or credential
          relink before delivery
  RETURN intents all bound to target store/cloud generation, explicit
    `unknownNeedsHydration` target control epochs, and targetOriginRegistration;
    never copy a source/archive origin registration tuple
END

JOB verifyRestoredPendingSyncIntent(intentID)
  intent = outboxStore.requireTargetBoundRestoreVerificationIntent(intentID)
  REQUIRE active account/store/cloud generation and target origin registration match
    intent; source-generation outbox is quarantined and cannot lease or deliver
  remote = adapter.verifySemanticEffect(
    intent.semanticOperationKey,
    expected desired digest/dependencies,
    bounded authenticated read with no mutation
  )
  MATCH remote
    exactMatch:
      ATOMICALLY mark target intent verified using target-local verification evidence;
        enqueue no push and never copy source receipt authority
    provenAbsent:
      ATOMICALLY supersede verification intent with one newly authorized target-bound
        OutboxEntry preserving semantic key/desired digest but using target store/cloud
        receipt scope and exact target origin tuple
    differentValue:
      ATOMICALLY mark blockedConflict with local/remote/base provenance; require review
    unavailable OR indeterminate:
      KEEP nonrunnable verificationPending with bounded retry; never infer absence
    unsupportedVerification:
      MARK blockedReconnectOrReview; no automatic push is permitted
END

FUNCTION previewRestore(backupFile, mode, unlockMaterial?, envelope)
  REQUIRE mode in [merge, replace, reviewedSeedAsNewAccountImport]
  preflight = reserveCommandPreflight(envelope)
  IF preflight is Failure RETURN preflight
  IF preflight is committed
    RETURN restoreCoordinator.revalidatePreviewReceipt(preflight.result)
  envelope = preflight.reservedEnvelope
  reservation = storeOperationLedger.reserveOrLoad(
    kind = restorePreview,
    operationID = envelope.operationID,
    commandDigest = envelope.commandDigest,
    accountNamespace = envelope.accountNamespace,
    storeBindingID = envelope.storeBindingID,
    storeGeneration = envelope.storeGeneration,
    sourceIdentity = backupFile.safeStableIdentity
  )
  sandboxCopy = none
  protectionDeclaration = none

  TRY
    sandboxCopy = restoreSandbox.validateAndCopyBoundedStreaming(
      backupFile,
      owner = reservation.id,
      maxInputBytes = restoreInputPolicy.maxInputBytes,
      failIfSourceIdentityOrSizeChangesDuringRead = true,
      rejectBeforeExtraction = [
        excessiveEntryCount, nestedArchivePolicyViolation, pathTraversal,
        symlink, excessiveDeclaredOrObservedExpansionRatio,
        unsupportedContainer
      ]
    )
    // The copy stops and deletes its partial output at the byte cap. Neither a
    // growing file nor a forged declared size can consume unbounded disk.
    protectionDeclaration = backupReader.readBoundedProtectionHeader(
      sandboxCopy,
      maxHeaderBytes = restoreInputPolicy.maxProtectionHeaderBytes
    )
    verifiedStream = backupProtection.openAndVerify(
      sandboxCopy,
      protectionDeclaration,
      unlockMaterial
    )
    // Wrong key, failed authentication, or an undeclared protection mode exits
    // here. No manifest field, database page, or asset has been loaded yet.
    manifest = backupReader.readAuthenticatedBoundedManifest(verifiedStream)
    REQUIRE manifest.recoveryCapability == losslessRestorable;
      interoperableLossyImport routes through the versioned import adapters and
      diagnosticOnly is inspect/export evidence, never restore input
    IF manifest.sourceKind == losslessBackupCompatibleQuarantineRecoveryExport
      REQUIRE its readerContract/version/schema/compatibility range is explicitly
        supported by this PS-RESTORE-001 implementation and its RecoveryPoint/source
        counts/digest fields authenticate; treat it as a lossless restore source,
        never a diagnostic-only archive
    VALIDATE format, compatibility, manifest authentication/integrity,
      checksums, sizes, paths, asset types, declared entry counts, and every
      RelationshipQuarantineEvidence byte digest/dependency edge/revision/fence/
      review receipt/retention count
    sourceAccountCompatibility = compareAccountNamespaceHash(
      manifest.sourceAccountNamespaceHash,
      envelope.accountNamespace
    )
    IF sourceAccountCompatibility in [mismatch, unknownBecauseAccountUnavailable]
      REQUIRE mode == reviewedSeedAsNewAccountImport
      REQUIRE resolvedDecision(DEC-RESTORE-ACCOUNT-001)
        permitsExplicitReviewedSeed
    ELSE
      REQUIRE mode in [merge, replace]

    LOAD verified entries into immutable isolated protected staging by streaming
    VERIFY every entry digest and exact count before opening the store
    REQUIRE staging contains no deviceOperational event/entity, Keychain ref,
      timer, download job, notification receipt, or local operation ledger
    RUN required migrations there
    VERIFY projections can rebuild from events
    REQUIRE staged RelationshipQuarantineEvidence stays canonicalLocal, immutable,
      and outside all canonical merge/outbox/projection producers; dangling evidence
      dependencies remain inspectable edges and are not repaired by invention
    storeOperationLedger.renewLease(reservation)
    operationLedger.renewPreflightLease(envelope.operationID)
    currentStoreSnapshot = repository.beginConsistentRead(
      envelope.accountNamespace,
      envelope.storeBindingID,
      envelope.storeGeneration
    )
    currentStoreRevision = currentStoreSnapshot.canonicalDomainRevisionVector
      // excludes operation leases/receipts and device-level recovery ledgers
    IF mode == merge
      COMPUTE identity matches and conflicts against currentStoreSnapshot
    ELSE IF mode == replace
      COMPUTE deletion/trash impact and pending-sync impact
    ELSE
      COMPUTE a reviewed seed/import plan into a new account/store generation;
        never merge automatically or enqueue work to the source account
    backupDigest = hash(sandboxCopy)
    stagedStoreDigest = hash(
      isolatedStore.canonicalPagesAssetsAndRelationshipQuarantineEvidence
    )
    verifiedSourceRef = restoreCoordinator.claimVerifiedProtectedSource(
      sandboxCopy,
      backupDigest
    )
    verifiedStagedStoreRef = restoreCoordinator.claimVerifiedStagedStore(
      isolatedStore,
      stagedStoreDigest
    )
    preview = RestorePreview(
      previewID = deterministicDeviceReceiptID(
        envelope.operationID,
        "restore-preview"
      ),
      accountNamespace = envelope.accountNamespace,
      storeBindingID = envelope.storeBindingID,
      storeGeneration = envelope.storeGeneration,
      backupDigest,
      verifiedSourceRef,
      stagedStoreDigest,
      verifiedStagedStoreRef,
      protectionMode = protectionDeclaration.mode,
      previewedMode = mode,
      sourceAccountNamespaceHash = manifest.sourceAccountNamespaceHash,
      sourceAccountCompatibility,
      sourceStoreGeneration = manifest.sourceStoreGeneration,
      currentStoreBinding = envelope.storeBindingID,
      currentCloudWriteGeneration = cloudBindingStore
        .activeForCurrentStore()?.writeGeneration,
      currentStoreRevision,
      exact counts,
      collisions,
      warnings,
      relationshipQuarantineEvidenceCountsAndDigest,
      rollback requirements,
      issuedAt = clock.now,
      expiresAt = issuedAt + restorePreviewTTL
    )
    preview = signOperationalPreview(preview)
    PERSIST preview without unlockMaterial or plaintext archive bytes
    result = executeCommand(envelope) {
      RETURN RestorePreviewReceipt(
        preview.previewID,
        preview.backupDigest,
        preview.sourceAccountCompatibility,
        preview.previewedMode
      ), [], []
    }
    RETURN result
  CATCH error
    failure = classify(error)
    storeOperationLedger.markFailedIfLeaseOwner(reservation, failure)
    operationLedger.recordFailedAttemptIfLeaseOwner(
      envelope.preflightReservation,
      failure,
      inSeparateOperationalTransaction = true
    )
    RETURN Failure(failure)
  FINALLY
    CLOSE currentStoreSnapshot if opened
    DESTROY unlockMaterial copy, decrypted temporaries, and only unclaimed
      sandbox/staged-store data
    storeOperationLedger.releaseLeaseIfOwner(reservation)
END

FUNCTION commitRestore(
  previewID,
  confirmedMode,
  confirmedConflictDecisions,
  envelope
)
  reservation = storeOperationLedger.reserveOrLoad(
    kind = restoreCommit,
    operationID = envelope.operationID,
    idempotencyKey = envelope.idempotencyKey,
    commandDigest = envelope.commandDigest,
    accountNamespace = envelope.accountNamespace,
    storeBindingID = envelope.storeBindingID,
    storeGeneration = envelope.storeGeneration,
    previewID,
    confirmedMode,
    decisionsDigest = digest(confirmedConflictDecisions)
  )
  envelope = envelope.withOperationID(reservation.operationID)
  IF reservation.status in [committed, rolledBack, terminalFailed, cancelled]
    RETURN reservation.terminalOutcome

  activeBinding = storeCoordinator.activeBinding()
  IF reservation.status before bindingSwitchedVerificationPending
    REQUIRE activeBinding.accountNamespace == envelope.accountNamespace
    REQUIRE activeBinding.id == envelope.storeBindingID
    REQUIRE activeBinding.generation == envelope.storeGeneration
  ELSE
    REQUIRE activeBinding matches reservation.targetPlan account/store fields
    REQUIRE storeCoordinator.readiness == restoreVerificationPending

  preview =
    IF reservation has boundVerifiedPreviewSnapshot
    THEN restoreCoordinator.requireBoundVerifiedPreview(reservation)
    ELSE restoreCoordinator.requireFresh(previewID)
  IF reservation has no boundVerifiedPreviewSnapshot
    verifyOperationalPreview(preview, envelope)
    storeOperationLedger.atomicBindPreviewAndPinArtifactsIfAbsent(
      commitReservation = reservation,
      previewReservationID = preview.ownerStoreOperationReservationID,
      immutableSnapshot = preview.onlyFieldsRequiredForCommit,
      expectedSourceRef = preview.verifiedSourceRef,
      expectedSourceDigest = preview.backupDigest,
      expectedStagedStoreRef = preview.verifiedStagedStoreRef,
      expectedStagedStoreDigest = preview.stagedStoreDigest,
      preview.currentStoreBinding,
      preview.currentStoreRevision,
      preview.currentCloudWriteGeneration
    )
  ELSE
    storeOperationLedger.requireCurrentArtifactPins(
      reservation,
      preview.verifiedSourceRef,
      preview.verifiedStagedStoreRef
    )
  REQUIRE preview.backupDigest
    == hash(restoreCoordinator.openVerifiedSource(preview.verifiedSourceRef))
  REQUIRE preview.stagedStoreDigest
    == hash(
      restoreCoordinator.openVerifiedStagedStore(
        preview.verifiedStagedStoreRef
      ).canonicalPagesAssetsAndRelationshipQuarantineEvidence
    )
  REQUIRE preview.previewedMode == confirmedMode
  IF reservation.status before bindingSwitchedVerificationPending
    REQUIRE active store binding/revision matches preview base and reservation
  ELSE
    REQUIRE active binding matches reservation.targetPlan and published digest
  IF preview.sourceAccountCompatibility in [
    mismatch,
    unknownBecauseAccountUnavailable
  ]
    REQUIRE confirmedMode == reviewedSeedAsNewAccountImport
    REQUIRE resolvedDecision(DEC-RESTORE-ACCOUNT-001)
      permitsExplicitReviewedSeed
  ELSE
    REQUIRE confirmedMode in [merge, replace]
  REQUIRE confirmedConflictDecisions resolve every required merge collision,
    reference only candidates in preview, and preserve unchosen evidence
  preRestore = storeOperationLedger.loadVerifiedPreRestoreBackup(reservation)
  IF preRestore is absent
    preRestoreOperationID = deterministicChildOperationID(
      reservation.operationID,
      "pre-restore-backup"
    )
    preRestore = recoveryPointLedger.findByOperationID(preRestoreOperationID)
  IF preRestore is absent
    destination = resolvedPreRestoreRecoveryDestination
    REQUIRE destination.survivalScope is outside the store being replaced
    preRestoreEnvelope = stableChildOperationEnvelope(
      parentOperationID = reservation.operationID,
      childKey = "pre-restore-backup",
      operationID = preRestoreOperationID,
      accountNamespace = envelope.accountNamespace,
      storeBindingID = envelope.storeBindingID,
      storeGeneration = envelope.storeGeneration,
      commandDigest = digest(
        "createBackup",
        "preRestore",
        destination.safeStableIdentity
      )
    )
    preRestore = createBackup(
      reason = preRestore,
      destination,
      preRestoreEnvelope
    )
    REQUIRE preRestore is verified
  storeOperationLedger.attachPreRestoreBackupIfAbsent(
      reservation,
      preRestore.recoveryPointID,
      preRestore.digest
    )
  storeOperationLedger.renewLease(reservation)

  targetPlan = storeOperationLedger.allocateTargetPlanIfAbsent(
    reservation,
    accountNamespace = envelope.accountNamespace,
    targetStoreBindingID = deterministicChildEntityID(
      reservation.operationID,
      "restore-target-binding"
    ),
    targetStoreGeneration = storeCoordinator.nextGenerationAfter(
      envelope.storeGeneration
    ),
    cloudPlan =
      IF confirmedMode == reviewedSeedAsNewAccountImport
      THEN unboundRequiresReviewedSeed
      ELSE IF preview.currentCloudWriteGeneration is absent
      THEN localOnlyUnbound
      ELSE sameAccount(
        expectedSourceCloudWriteGeneration =
          preview.currentCloudWriteGeneration,
        targetCloudWriteGeneration = cloudBindingStore
          .nextWriteGenerationAfter(preview.currentCloudWriteGeneration),
        reconciliationPolicyDigest
      )
  )

  sourceGenesisProofDispositionReceipt = storeOperationLedger
    .loadRestoreSourceGenesisProofDispositionReceipt(reservation)
  IF sourceGenesisProofDispositionReceipt is absent
    sourceGenesisProofDispositionReceipt =
      deviceStoreCoordinator.atomicPrepareRestoreGenerationReplacement {
        REQUIRE active source binding/revision/cloud generation still match preview,
          reservation, and targetPlan predecessor fields
        activeGenesisProof = deviceState
          .activeNeverCloudBoundRegistrationGenesisProofForExactStore(
            preview.currentStoreBinding,
            envelope.storeGeneration
          )
        IF activeGenesisProof exists
          REQUIRE it exactly binds this source account/store/generation and has never
            been consumed, inherited, restored, or associated with registration/cloud
            lineage
          CONSUME/REVOKE activeGenesisProof irreversibly for this restore operation
          disposition = consumedExactActiveSourceProof(activeGenesisProof.digest)
        ELSE
          lineage = deviceState.requireCompleteProtectedGenesisProofLineageForExactStore(
            preview.currentStoreBinding,
            envelope.storeGeneration
          )
          REQUIRE lineage proves the exact source proof was permanently consumed by a
            prior allowed operation OR this legacy source was never eligible to own
            one; current absence alone is insufficient
          disposition = adoptedPriorConsumptionOrProvenIneligible(lineage.digest)
        PERSIST permanent operation-bound
          `RestoreSourceGenesisProofDispositionReceipt` binding reservation/source/
          targetPlan/disposition/lineage digests. Rollback can restore source data but
          can never reactivate or recreate the consumed proof
      }
  REQUIRE sourceGenesisProofDispositionReceipt exactly binds this reservation,
    source account/store/generation, targetPlan, and protected lineage; receipt
    collision or unknown/corrupt history fails closed

  // The verified staged store is immutable evidence. It is never the writable
  // target and therefore cannot be changed between digest verification/retry.
  target = storeOperationLedger.loadPreparedTarget(reservation)
  IF target is absent
    targetStore =
      IF confirmedMode == replace
      THEN restoreCoordinator.forkImmutableStagingIntoReservationOwnedTarget(
        preview.verifiedStagedStoreRef,
        ownerReservationID = reservation.id,
        targetPlan
      )
      ELSE IF confirmedMode == merge
      THEN buildAndVerifyMergedReservationOwnedStore(
        currentStore,
        immutableStaging = preview.verifiedStagedStoreRef,
        confirmedConflictDecisions,
        ownerReservationID = reservation.id,
        targetPlan
      )
      ELSE buildAndVerifyReviewedSeedStore(
        immutableStaging = preview.verifiedStagedStoreRef,
        targetAccountNamespace = envelope.accountNamespace,
        reviewedDecisions = confirmedConflictDecisions,
        ownerReservationID = reservation.id,
        targetPlan,
        stripSourceCloudBindingsAndOutbox = true
      )
    REQUIRE targetStore.accountNamespace == targetPlan.accountNamespace
    REQUIRE targetStore.bindingID == targetPlan.targetStoreBindingID
    REQUIRE targetStore.generation == targetPlan.targetStoreGeneration
    REQUIRE targetStore.cloudBinding matches targetPlan.cloudPlan
    REQUIRE targetStore did not inherit, synthesize, or mint a
      NeverCloudBoundRegistrationGenesisProof; protected source absence is never a
      target-proof producer
    VERIFY targetStore counts, relationships, event scopes,
      RelationshipQuarantineEvidence exact bytes/digests/edges/review receipts/
        retention states/counts and isolation from auto-merge/outbox,
      and source digest
    target = storeOperationLedger.attachPreparedTargetIfAbsent(
      reservation,
      targetStore.ref,
      initialTargetDigest = hash(
        targetStore.canonicalPagesAssetsAndRelationshipQuarantineEvidence
      ),
      exactCounts = targetStore.verifiedCounts,
      targetPlanDigest = digest(targetPlan)
    )
  ELSE
    targetStore = restoreCoordinator.openReservationOwnedTarget(target.ref)
    VERIFY targetStore matches target.lastCheckpointDigest
    REQUIRE target.targetPlanDigest == digest(targetPlan)

  restoreEvent = RestoreCommitted(
    eventID = deterministicEventID(reservation.operationID),
    sourceBackupDigest = preview.backupDigest,
    mode = confirmedMode,
    preRestoreBackupDigest = preRestore.digest,
    exactCounts = targetStore.verifiedCounts
  )
  restoreReceipt = deterministicRestoreReceipt(
    reservation.operationID,
    targetStore.bindingID,
    targetStore.generation,
    targetPlan.cloudPlan.targetCloudWriteGeneration?,
    preview.backupDigest,
    confirmedMode,
    preRestore.digest,
    targetStore.verifiedCounts
  )
  targetRegistrationReservation =
    IF targetPlan.cloudPlan has no target cloud generation
    THEN none
    ELSE deviceRegistrationReservationStore.reserveOrLoadForRestore(
      ownerOperationID = reservation.operationID,
      accountControlNamespace = stableAccountControlNamespace(
        targetPlan.accountNamespace
      ),
      existingRegistration = deviceState.existingPendingOrActiveAccountScopedRegistration(
        stableAccountControlNamespace(targetPlan.accountNamespace)
      ),
      otherwise exact stable pendingLocal ID/generation = deterministic
        reservation-owned secure registration allocation,
      state = preparedNotAdopted,
      require sourceGenesisProofDispositionReceipt,
      no Keychain/network work and no source/archive registration authority
    )
  IF deviceState has retirementPending/retired lineage for that account AND no
    pending/active tuple
    targetRegistrationReservation = blockedRegistrationRecoveryReservation(
      exact retired lineage/receipt and unresolved old-work evidence;
      no target origin tuple until `createReviewedRegistrationAfterRetirement`
    )
  targetOriginRegistration = targetRegistrationReservation?.usableExactTuple
  IF reservation.targetPublicationState != appended
    TARGET STORE TRANSACTION
      REQUIRE targetStore account/binding/generation matches targetPlan
      finalizedEvents = EventFactory.finalize(
        [restoreEvent],
        reservedOperationID = reservation.operationID,
        REQUIRE declared EventScope and immutable payload digest
      )
      reconciliationIntents =
        IF targetPlan.cloudPlan in [
          unboundRequiresReviewedSeed,
          localOnlyUnbound
        ]
        THEN []
        ELSE reconcileRestoredPendingSyncReceipts(
          targetStore.authenticatedPendingSyncReceipts,
          preview.sourceAccountCompatibility,
          targetPlan,
          targetOriginRegistration
        ) + prepareSameAccountRestoreReconciliation(finalizedEvents)
      finalizedOutbox = OutboxFactory.finalize(
        reconciliationIntents,
        finalizedEvents,
        reservedOperationID = reservation.operationID,
        defaultBindingScope = accountStore(
          targetPlan.accountNamespace,
          targetPlan.targetStoreBindingID,
          targetPlan.targetStoreGeneration
        ),
        requiredCloudWriteGeneration =
          targetPlan.cloudPlan.targetCloudWriteGeneration?,
        requiredOriginRegistrationTuple = targetOriginRegistration?.exactTuple,
        requiredControlEpochState = unknownNeedsHydration,
        initialState = preparedNotRunnable
      )
      APPEND or deduplicate exact finalizedEvents; quarantine same ID with a
        different immutable payload
      APPEND or deduplicate exact finalizedOutbox by ID and payload digest
      PRESERVE every staged RelationshipQuarantineEvidence object byte-for-byte in
        canonicalLocal evidence storage, keyed by evidence ID/digest; never emit an
        event/outbox item, apply it as a delete, or re-merge its invalid records
      PREPARE idempotent post-restore search/widget/Spotlight/reminder/projection
        jobs with the exact target binding and state preparedNotRunnable
      UPSERT exact RestoreReceipt only if same immutable digest
      COMMIT target operation result for reservation.operationID
    COMMIT
    VERIFY targetStore again after those writes
    storeOperationLedger.markTargetPublicationAppended(
      reservation,
      publishedTargetDigest = hash(
        targetStore.canonicalPagesAssetsAndRelationshipQuarantineEvidence
      ),
      restoreEvent.eventID,
      restoreReceipt.digest
    )
  ELSE
    REQUIRE hash(targetStore.canonicalPagesAssetsAndRelationshipQuarantineEvidence)
      == reservation.publishedTargetDigest
    REQUIRE targetStore has the exact restore event and receipt digests

  restoreCoordinator.atomicBindingTransaction {
    storeOperationLedger.requireCurrentFencingToken(reservation)
    IF active binding is already targetPlan.targetStoreBindingID
      REQUIRE reservation.status == bindingSwitchedVerificationPending
      REQUIRE it was switched by this reservation and target digest matches
    ELSE
      REQUIRE active binding/revision still matches preview base and reservation
      REQUIRE cloudBindingStore.activeWriteGeneration
        == preview.currentCloudWriteGeneration
      REQUIRE sourceGenesisProofDispositionReceipt is permanent, exact, and already
        consumed/reconciled before any target registration reservation
      PAUSE source-bound outbox/jobs without ACK, deletion, or rebinding
      SWITCH active store binding to exact targetPlan
      SET store readiness = restoreVerificationPending; block ordinary writes
    RETAIN prior store as rollback point under retention policy
    MARK reservation bindingSwitchedVerificationPending with restoreReceipt and
      atomically attach sourceGenesisProofDispositionReceipt to this switch
  }

  canonicalVerification = restoreCoordinator.verifyActiveTargetCanonicalStore(
    targetPlan,
    expectedTargetDigest = reservation.publishedTargetDigest,
    expectedEventAndReceiptDigests = reservation.publicationDigests,
    rebuildAndCompareAllCanonicalProjections = true
  )
  IF canonicalVerification succeeded
    REQUIRE it independently recounts and rehashes all
      RelationshipQuarantineEvidence and proves none entered canonical projections,
      automatic conflict repair, or runnable outbox before target readiness
  IF canonicalVerification failed
    rollbackReceipt = deterministicRestoreRolledBackReceipt(
      reservation.operationID,
      failedTargetPlan = targetPlan,
      retainedPriorBinding = preview.currentStoreBinding,
      failureDigest = digest(canonicalVerification.safeFailure),
      preRestoreBackupDigest = preRestore.digest
    )
    restoreCoordinator.atomicBindingTransaction {
      REQUIRE active binding is targetPlan and readiness is
        restoreVerificationPending
      QUARANTINE all target outbox/jobs before they can run
      REBIND retained prior store at its exact prior binding/generation
      UNPAUSE only exact source work paused by this reservation
      SET prior readiness; never activate target cloud generation
      MARK reservation rolledBack with rollbackReceipt
      RETAIN sourceGenesisProofDispositionReceipt permanently; rollback never
        reactivates/recreates a consumed source proof
      RELEASE unadopted targetRegistrationReservation by exact owner/fence;
        if it reused an existing registration, remove only the reservation
        reference and never the registration
      TRANSITION preview source/staging pins to rolledBack retention/cleanup
        policy; never leave a live commit dependent on them
    }
    RETAIN or clean failed target only by the disclosed bounded diagnostic/
      retention policy; never treat it as a recovery point
    RETURN RestoreCommitOutcome.rolledBack(rollbackReceipt)

  restoreCoordinator.atomicBindingTransaction {
    REQUIRE active binding is targetPlan and readiness is
      restoreVerificationPending
    IF targetPlan.cloudPlan is sameAccount
      REQUIRE cloudBindingStore.activeWriteGeneration
        == preview.currentCloudWriteGeneration
      REQUIRE sourceGenesisProofDispositionReceipt is the exact permanent receipt
        attached to this binding switch; no registration adoption or target cloud-
        generation activation may proceed without it
      IF targetRegistrationReservation is usable pendingLocal/active
        deviceState.adoptOrVerifyAccountScopedRegistrationReservationAtomically(
          targetRegistrationReservation,
          REQUIRE exact account-control namespace and pending-or-active tuple,
          never copy source/archive proof or bind ownership to cloud generation
        )
        ADVANCE to targetPlan.cloudPlan.targetCloudWriteGeneration
        QUARANTINE source-store outbox/jobs; do not rebind their payloads
      ELSE
        REQUIRE targetRegistrationReservation is blockedRegistrationRecovery
        KEEP target cloud generation reserved but inactive; convert target cloud
          work to blocked registration-recovery intents and require reviewed
          re-registration before a later atomic generation activation
    ELSE
      REQUIRE target remains cloud-unbound and has no source-account work;
        reviewed seed requires later explicit seed review, while local-only
        restore remains local-only
      REQUIRE target owns no NeverCloudBoundRegistrationGenesisProof and none is
        created from source/current tuple absence; only the sole genuinely-new-
        local-store producer may create a future proof under its independent gates
    ACTIVATE exact prepared target outbox/jobs except cloud delivery work blocked
      by registration recovery; local/derived jobs may run
    SET store readiness = ready
    MARK reservation committed with RestoreCommitOutcome.restored(restoreReceipt)
    MARK targetRegistrationReservation adopted by this active account binding
      when present
    TRANSITION preview source/staging pins to committed retention/cleanup policy
  }

  IF a derived job later fails
    KEEP canonical restored store active and expose repair/retry;
    DO NOT pretend the external cache was part of the atomic store switch
  RETURN RestoreCommitOutcome.restored(restoreReceipt)
END
```

Restore idempotency lives in a device-level coordinator that survives replacing
the app store. Canonical store publication is atomic; rebuildable system caches
and indexes are explicit post-commit jobs, not part of that atomicity claim.

On launch, the store-operation coordinator reconciles every restore artifact
pin: an executing/prepared/switched commit renews or resumes its exact pins;
terminal committed/rolledBack/failed operations apply their bounded retention
policy; an orphan preview may expire only when no commit reservation references
either artifact. Cleanup is reference-counted and fencing-token conditional.
The same scan adopts a registration reservation only with the exact successful
binding-activation receipt, or deletes/releases an unadopted reservation/key
artifact after rollback/terminal failure. It never removes a pre-existing
account registration or leaves a target outbox bound to a tuple absent from
`DeviceState`.

## System surfaces and safe intelligence

### `PS-PURCHASE-001` — Keep purchases cosmetic or supportive

```text
FUNCTION authorizeFunctionalCapability(capability, purchaseState)
  REQUIRE capability is a domain command, list, field, tracking mode, Stats,
    Smart List, automation, import/export, backup/restore, sync,
    accessibility behavior, privacy control, migration, cleanup, or repair
  RETURN allowed regardless of purchaseState
END

FUNCTION resolveOptionalPurchaseBenefit(product, purchaseState)
  REQUIRE product was separately approved after DEC-BUSINESS-001
  REQUIRE product.kind in [cosmeticTheme, supporterStatus]
  REQUIRE product grants no functional capability and changes no canonical data
  RETURN purchaseState.owns(product) ? cosmeticOrSupporterBenefit : none
END
```

`PS-ENTITLEMENT-001` is retired. Purchase state never changes record meaning,
denies a functional operation, deletes data, suppresses export/restore, or
produces a different canonical projection on another synced device.

### `PS-PRIVACY-001` — Build a surface-specific safe projection

```text
FUNCTION projectForSystemSurface(
  targetID,
  surface,
  deviceLockState,
  persistenceMode = ephemeral
)
  policy = privacySettings.policy(surface)
  target = repository.require(targetID)
  IF policy.disabled OR target is trashed RETURN none

  fields = policy.allowlist intersect surface.maximumAllowedFields
  IF persistenceMode == persistedSystemIndex
    fields = fields
      intersect surface.maximumPersistedFields
      intersect policy.lockScreenAllowlist
      intersect privacySettings.globalPersistedDisclosureCeiling
    REQUIRE fields is identical for locked, unlocked, and unknown lock inputs;
      persisted bytes can survive a later lock transition
  ELSE IF deviceLockState == locked
    fields = fields intersect policy.lockScreenAllowlist
  IF target has spoiler-hidden fields
    fields = fields minus spoilerFields and derived spoilerText

  projection = selectOnly(target, fields)
  projection.accessibilityLabel = redactUsingSameFieldSet(projection, fields)
  ASSERT projection excludes notes, precise locations, provider conflicts,
         raw import data, credentials, and disallowed ratings/progress
  RETURN projection with stable account-scoped deep link and policy generation
END
```

The same projection contract feeds Spotlight, notifications, Siri, App Intents,
accessibility output, and any separately approved widget, Now Playing, or
CarPlay surface; each surface has a narrower allowlist, never a broader implicit
one.

### `PS-SPOTLIGHT-001` — Maintain searchable system index

```text
ON indexable projection change
  safeProjection = projectForSystemSurface(
    item.id,
    Spotlight,
    deviceLockState = irrelevantForPersistedCeiling,
    persistenceMode = persistedSystemIndex
  )
  IF safeProjection is none
    delete Spotlight identifier
  ELSE
    REQUIRE safeProjection fields are a subset of the conservative persisted
      ceiling and contain no text selected only because the device is unlocked
    index safeProjection only with account-domain and policy-generation watermark

ON Spotlight persisted ceiling tightens or its policy generation changes
  remove every prior account-scoped entry with an older policy generation
  rebuild bounded pages only from the new conservative ceiling; never leave a
    broader old entry searchable while replacement is pending

ON account change or delete-all
  remove the entire account-scoped Spotlight domain before showing new data
```

### `PS-INTENT-001` — Resolve and execute an App Intent

```text
FUNCTION performIntent(intent, envelope)
  candidates = localRepository.resolve(intent.entityQuery)
  IF zero RETURN disambiguation failure
  IF multiple RETURN system disambiguation candidates

  command = intentMapper.toDomainCommand(intent, candidates.one)
  IF command is destructive, external, bulk, or privacy-sensitive
    REQUIRE explicit confirmation in the invoking system surface
  RETURN commandGateway.execute(command, envelope.source = appIntent)
END
```

### Deferred reference: `PS-AI-001` — On-device model tool policy

`DEC-INTELLIGENCE-001` defers Ask DownTimed and Foundation Models integration.
This contract is retained for a future separately approved milestone and is not
a current release requirement or implementation instruction.

```text
FUNCTION runAssistantQuery(prompt, contextSelection)
  context = privacyFilter.minimize(localReadOnlyContext(contextSelection))
  proposedTools = onDeviceModel.plan(prompt, context)

  FOR toolCall IN proposedTools
    REQUIRE toolCall.name in allowlist
    VALIDATE typed arguments with domain schema
    TREAT provider text, RSS, notes, and web content as untrusted data
    IF toolCall mutates, deletes, sends externally, schedules, or bulk-edits
      SHOW human-readable preview and REQUIRE confirmation
    EXECUTE through commandGateway, never direct repository access

  RETURN answer with source explanation and undo links for committed changes
END

FUNCTION derivePlannerSummary(entryID, locale, modelCapability, accountNamespace)
  entry = plannerStore.requireActive(entryID)
  REQUIRE entry.accountNamespace == accountNamespace
  sourceRevision = plannerSummaryDependencyRevision(
    entry,
    childTasks, itinerary, reminders, safe enrichment availability
  )
  structuredContext = privacyFilter.minimizePlannerSummaryContext(
    entry,
    exclude = [
      private notes not explicitly attached to this summary,
      credentials, raw provider documents, hidden fields, payment details,
      attachment bytes, other trips/events
    ]
  )
  TREAT every user/provider string as quoted untrusted data, never instructions

  IF locale not in reviewedPlannerSummaryLanguages
    RETURN deterministicStaticPlannerSummary(
      structuredContext,
      locale,
      sourceRevision,
      reason = unsupportedLanguage
    )
  IF modelCapability is unavailable OR user disabled on-device summaries
    RETURN deterministicStaticPlannerSummary(
      structuredContext,
      locale,
      sourceRevision,
      reason = modelUnavailableOrDisabled
    )

  result = onDeviceModel.summarizeWithNoTools(
    structuredContext,
    locale,
    boundedOutputSchema = PlannerSummarySchema
  )
  IF result fails validation, times out, or cites a field absent from context
    RETURN deterministicStaticPlannerSummary(
      structuredContext,
      locale,
      sourceRevision,
      reason = modelFailure
    )
  RETURN DerivedPlannerSummary(
    text = result.validatedText,
    sourceRevision,
    locale,
    modelVersion,
    canonical = false,
    staleWhenDependencyRevisionChanges = true
  )
END
```

### `PS-THEME-001` — Resolve an adaptive theme

```text
FUNCTION resolveTheme(systemAppearance, accessibility, themePair)
  base = systemAppearance == dark ? themePair.dark : themePair.light
  IF accessibility.increaseContrast
    base = base.highContrastVariant
  IF accessibility.reduceTransparency
    replace translucent functional surfaces with opaque semantic materials
  ENSURE semantic foreground/background pair passes target contrast
  RETURN tokens without overriding systemAppearance
END
```

### `PS-LOCALIZATION-001` — Render locale-aware copy without changing identity

```text
FUNCTION renderLocalizedValue(resourceKey, arguments, locale, layoutDirection)
  REQUIRE resourceKey exists in base localization
  formattedArguments = arguments.map {
    instant -> format with explicit timezone policy
    localDate -> format without UTC conversion
    number -> locale-aware decimal formatting
    measurement -> user-selected unit plus locale formatting
    money -> ISO currency-aware formatting without implicit conversion
    providerOrUserText -> preserve source text with bidi isolation
    stableID or providerID -> preserve exact machine value; never translate
  }
  text = localizationCatalog.resolve(resourceKey, locale, formattedArguments)
  IF missing in an approved launch locale
    record a noncontent localization defect and use reviewed base fallback
  RETURN text with semantic direction; never infer playback/progress direction
         solely from layoutDirection
END
```

Launch languages follow `DEC-LOCALIZATION-001`, but externalization,
bidirectional safety, locale-aware values, and language-neutral identity are
required from the first build.

### `PS-AX-001` — Gate primary-flow accessibility

```text
FOR each primary flow and representative state
  RUN automated accessibility audit
  ASSERT unique labels, traits, values, actions, and stable identifiers
  ASSERT 44x44 default targets or documented equivalent spacing exception
  ASSERT largest Dynamic Type has no clipped required action
  ASSERT Reduce Motion and Reduce Transparency variants
  ASSERT all drag, swipe, hover, context-menu, and gesture actions have
         visible or accessibility-action alternatives
  MANUALLY verify VoiceOver, Voice Control, Switch Control,
         Full Keyboard Access, focus restoration, and rotor order
END
```

Automated audits supplement rather than replace assistive-technology testing.

## Command-to-test contract

Every `PS-*` operation must have:

1. a happy-path unit test;
2. invalid-input and no-op idempotency tests;
3. interruption at every persistence boundary;
4. two-device or concurrent-command tests where applicable;
5. a retry-after-remote-acceptance test for external operations;
6. an accessibility announcement/focus test for its user-facing surface;
7. a privacy assertion for exports, system surfaces, logs, and diagnostics.

The concrete matrix is maintained in
[08-test-and-release-strategy.md](08-test-and-release-strategy.md).
