import Accessibility
import DownTimedApplication
import SwiftUI

@MainActor
public struct RootSceneActions {
  public var keepPrivateCloudEnabled: (() -> Void)?
  public var useThisDeviceOnly: (() -> Void)?
  public var deleteReviewedLegacyLibrary: (() -> Void)?
  public var keepReviewedLegacyLibraryClosed: (() -> Void)?
  public var migrateLocalLibrary: (() -> Void)?
  public var discardInterruptedMigration: (() -> Void)?
  public var adoptVerifiedMigration: (() -> Void)?
  public var activateRecoveryGeneration: (() -> Void)?
  public var retry: (() -> Void)?

  public init(
    keepPrivateCloudEnabled: (() -> Void)? = nil,
    useThisDeviceOnly: (() -> Void)? = nil,
    deleteReviewedLegacyLibrary: (() -> Void)? = nil,
    keepReviewedLegacyLibraryClosed: (() -> Void)? = nil,
    migrateLocalLibrary: (() -> Void)? = nil,
    discardInterruptedMigration: (() -> Void)? = nil,
    adoptVerifiedMigration: (() -> Void)? = nil,
    activateRecoveryGeneration: (() -> Void)? = nil,
    retry: (() -> Void)? = nil
  ) {
    self.keepPrivateCloudEnabled = keepPrivateCloudEnabled
    self.useThisDeviceOnly = useThisDeviceOnly
    self.deleteReviewedLegacyLibrary = deleteReviewedLegacyLibrary
    self.keepReviewedLegacyLibraryClosed = keepReviewedLegacyLibraryClosed
    self.migrateLocalLibrary = migrateLocalLibrary
    self.discardInterruptedMigration = discardInterruptedMigration
    self.adoptVerifiedMigration = adoptVerifiedMigration
    self.activateRecoveryGeneration = activateRecoveryGeneration
    self.retry = retry
  }
}

@MainActor
public struct RootScene: View {
  private let phase: RootPhase
  @Bindable private var router: SceneRouter
  private let trackerStore: TrackerFeatureStore?
  private let actions: RootSceneActions

  public init(
    phase: RootPhase,
    router: SceneRouter,
    trackerStore: TrackerFeatureStore? = nil,
    actions: RootSceneActions = RootSceneActions()
  ) {
    self.phase = phase
    _router = Bindable(wrappedValue: router)
    self.trackerStore = trackerStore
    self.actions = actions
  }

  public var body: some View {
    sheetConfiguredContent
      .accessibilityIdentifier("dt.root")
      .task(id: trackerStore.map(ObjectIdentifier.init)) {
        await trackerStore?.load()
      }
      .onChange(of: trackerStore?.routeRequest) { _, route in
        guard let route else { return }
        router.open(route)
        trackerStore?.clearRouteRequest()
      }
  }

  @ViewBuilder
  private var sheetConfiguredContent: some View {
    if let trackerStore {
      rootContent
        .sheet(item: captureSheetBinding) { _ in
          ManualCaptureSheet(store: trackerStore)
        }
    } else {
      rootContent
    }
  }

  private var captureSheetBinding: Binding<SheetDestination?> {
    Binding(
      get: {
        router.sheet == .capture ? .capture : nil
      },
      set: { destination in
        router.sheet = destination
      }
    )
  }

  @ViewBuilder
  private var rootContent: some View {
    switch phase {
    case .launching:
      ProgressView(RootSceneCopy.openingDownTimed)

    case .installingLocalLibrary:
      ProgressView(RootSceneCopy.preparingYourLibrary)

    case .onboarding:
      OnboardingFlowView(
        repairingReceipt: false,
        keepPrivateCloudEnabled: actions.keepPrivateCloudEnabled,
        useThisDeviceOnly: actions.useThisDeviceOnly
      )

    case .onboardingRepairRequired:
      OnboardingFlowView(
        repairingReceipt: true,
        keepPrivateCloudEnabled: actions.keepPrivateCloudEnabled,
        useThisDeviceOnly: actions.useThisDeviceOnly
      )

    case .legacyReviewRequired(let memberNames):
      LegacyLibraryReviewView(
        memberNames: memberNames,
        deleteAction: actions.deleteReviewedLegacyLibrary,
        keepClosedAction: actions.keepReviewedLegacyLibraryClosed
      )

    case .legacyLibraryKeptClosed(let memberNames):
      BootstrapReviewContainer(
        title: RootSceneCopy.libraryKeptClosed,
        subtitle: RootSceneCopy.reviewedLibraryRemainsUnchanged,
        systemImage: "externaldrive.badge.checkmark"
      ) {
        VStack(alignment: .leading, spacing: 12) {
          Text(RootSceneCopy.unchangedFiles)
            .font(.headline)
          ForEach(memberNames, id: \.self) { memberName in
            Label(memberName, systemImage: "doc")
              .textSelection(.enabled)
              .accessibilityLabel(RootSceneCopy.unchangedLibraryFile(memberName))
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(DownTimedInterfacePalette.subtleFill, in: .rect(cornerRadius: 12))

        Button(RootSceneCopy.reviewAgain) {
          actions.retry?()
        }
        .buttonStyle(.borderedProminent)
        .tint(DownTimedInterfacePalette.lime)
        .foregroundStyle(.black)
        .disabled(actions.retry == nil)
        .accessibilityIdentifier("dt.store.legacy.review-again")
      }

    case .protectedDataUnavailable:
      BootstrapUnavailableView(
        title: RootSceneCopy.downTimedIsLocked,
        systemImage: "lock",
        description: RootSceneCopy.unlockDeviceDescription,
        footnote: RootSceneCopy.protectedDataFootnote,
        actionTitle: RootSceneCopy.tryAgain,
        actionIdentifier: "dt.store.protected.retry",
        action: actions.retry
      )

    case .migrationRequired:
      BootstrapUnavailableView(
        title: RootSceneCopy.libraryUpdateRequired,
        systemImage: "arrow.triangle.2.circlepath",
        description: RootSceneCopy.verifiedEarlierLibraryDescription,
        footnote: RootSceneCopy.updatePreparedSeparatelyFootnote,
        actionTitle: RootSceneCopy.updateLibrary,
        actionIdentifier: "dt.store.migration.start",
        action: actions.migrateLocalLibrary
      )

    case .migrationRecoveryRequired(let recoveryPhase):
      MigrationRecoveryView(
        phase: recoveryPhase,
        discardAction: actions.discardInterruptedMigration,
        adoptAction: actions.adoptVerifiedMigration
      )

    case .generationRecoveryRequired:
      GenerationRecoveryView(
        activateAction: actions.activateRecoveryGeneration
      )

    case .readyLocal:
      AdaptiveRootView(phase: phase, router: router, trackerStore: trackerStore)

    case .failed(let reason):
      BootstrapReviewContainer(
        title: reason.title,
        subtitle: reason.message,
        systemImage: reason.systemImage
      ) {
        if let retry = actions.retry {
          Button(RootSceneCopy.tryAgain, action: retry)
            .buttonStyle(.borderedProminent)
            .tint(DownTimedInterfacePalette.lime)
            .foregroundStyle(.black)
            .accessibilityIdentifier("dt.store.retry")
        }
      }
    }
  }
}

extension LocalLibraryBootstrapFailure {
  fileprivate var title: String {
    switch self {
    case .onboardingChoiceConflict:
      RootSceneCopy.privacyChoiceChanged
    case .onboardingReceiptRequiresAttention:
      RootSceneCopy.privacyChoiceNeedsAttention
    case .localStoreRequiresAttention:
      RootSceneCopy.libraryCouldNotOpen
    case .temporarilyUnavailable:
      RootSceneCopy.downTimedIsBusy
    }
  }

  fileprivate var systemImage: String {
    switch self {
    case .onboardingChoiceConflict:
      "arrow.triangle.2.circlepath"
    case .onboardingReceiptRequiresAttention:
      "doc.badge.exclamationmark"
    case .localStoreRequiresAttention:
      "externaldrive.badge.exclamationmark"
    case .temporarilyUnavailable:
      "hourglass"
    }
  }

  fileprivate var message: String {
    switch self {
    case .onboardingChoiceConflict:
      RootSceneCopy.anotherWindowChangedPrivacyChoice
    case .onboardingReceiptRequiresAttention:
      RootSceneCopy.privacyChoiceCouldNotBeVerified
    case .localStoreRequiresAttention:
      RootSceneCopy.localLibraryCouldNotBeOpened
    case .temporarilyUnavailable:
      RootSceneCopy.privacyChoiceTemporarilyUnavailable
    }
  }
}

@MainActor
private struct OnboardingFlowView: View {
  private enum Step: Hashable {
    case ownership
    case privateCloud
  }

  let repairingReceipt: Bool
  let keepPrivateCloudEnabled: (() -> Void)?
  let useThisDeviceOnly: (() -> Void)?
  @State private var step = Step.ownership
  @AccessibilityFocusState private var focusedStep: Step?
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    ScrollView {
      Group {
        switch step {
        case .ownership:
          ownershipStep
        case .privateCloud:
          privateCloudStep
        }
      }
      .frame(maxWidth: 840, alignment: .leading)
      .padding(.horizontal, 24)
      .padding(.vertical, 48)
      .frame(maxWidth: .infinity)
    }
    .id(step)
    .background(DownTimedInterfacePalette.groupedBackground)
    .onAppear {
      focusedStep = step
    }
    .onChange(of: step) { _, newStep in
      focusedStep = newStep
    }
  }

  private var ownershipStep: some View {
    VStack(alignment: .leading, spacing: 24) {
      VStack(alignment: .leading, spacing: 8) {
        Text(
          repairingReceipt
            ? RootSceneCopy.reviewYourPrivacyChoice
            : RootSceneCopy.welcomeToDownTimed
        )
        .font(.largeTitle.bold())
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($focusedStep, equals: .ownership)
        Text(
          repairingReceipt
            ? RootSceneCopy.savedChoiceCouldNotBeVerified
            : RootSceneCopy.privateDowntimePlace
        )
        .font(.title3)
        .foregroundStyle(DownTimedInterfacePalette.supportingText)
      }

      if repairingReceipt {
        GroupBox {
          Label(
            RootSceneCopy.libraryStaysClosedDuringRepair,
            systemImage: "lock.doc"
          )
          .font(.headline)
          Text(RootSceneCopy.exactReceiptRepairDescription)
            .foregroundStyle(DownTimedInterfacePalette.supportingText)
            .padding(.top, 4)
        }
        .accessibilityIdentifier("dt.onboarding.repair-notice")
      }

      GroupBox(RootSceneCopy.yourLibraryBelongsToYou) {
        VStack(alignment: .leading, spacing: 20) {
          Text(RootSceneCopy.localLibraryFirstDescription)
          OwnershipPrinciple(
            title: RootSceneCopy.privateByDefault,
            description: RootSceneCopy.privateByDefaultDescription
          )
          OwnershipPrinciple(
            title: RootSceneCopy.youKeepOwnership,
            description: RootSceneCopy.youKeepOwnershipDescription
          )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
      }

      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: 16) {
          ownershipFootnote
          continueButton
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      } else {
        HStack(alignment: .center) {
          ownershipFootnote
          Spacer()
          continueButton
        }
      }
    }
  }

  private var privateCloudStep: some View {
    VStack(alignment: .leading, spacing: 24) {
      VStack(alignment: .leading, spacing: 8) {
        Text(RootSceneCopy.privateICloudPreference)
          .font(.largeTitle.bold())
          .accessibilityAddTraits(.isHeader)
          .accessibilityFocused($focusedStep, equals: .privateCloud)
        Text(RootSceneCopy.choosePrivacyPolicy)
          .font(.title3)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)
      }

      GroupBox {
        VStack(alignment: .leading, spacing: 14) {
          cloudStatusHeader
          Text(RootSceneCopy.preferenceDoesNotEnableSync)
            .foregroundStyle(DownTimedInterfacePalette.supportingText)
          Label(
            RootSceneCopy.noDataUploaded,
            systemImage: "internaldrive"
          )
          .font(.subheadline.bold())
          .padding()
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(DownTimedInterfacePalette.subtleFill, in: .rect(cornerRadius: 12))
        }
      }

      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: 16) {
          cloudChoiceButtons
          cloudChoiceFootnote
        }
      } else {
        ViewThatFits(in: .horizontal) {
          HStack {
            cloudChoiceFootnote
            Spacer()
            cloudChoiceButtons
          }
          VStack(alignment: .leading, spacing: 16) {
            cloudChoiceButtons
            cloudChoiceFootnote
          }
        }
      }
    }
  }

  private var cloudChoiceButtons: some View {
    Group {
      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: 12) {
          deviceOnlyButton
          keepPrivateCloudButton
        }
      } else {
        HStack {
          deviceOnlyButton
          keepPrivateCloudButton
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var ownershipFootnote: some View {
    Text(RootSceneCopy.noSignInRequired)
      .font(.footnote)
      .foregroundStyle(DownTimedInterfacePalette.supportingText)
  }

  private var continueButton: some View {
    Button {
      step = .privateCloud
    } label: {
      Text(RootSceneCopy.continueAction)
        .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil)
    }
    .buttonStyle(.borderedProminent)
    .tint(DownTimedInterfacePalette.lime)
    .foregroundStyle(.black)
    .accessibilityIdentifier("dt.onboarding.continue")
  }

  @ViewBuilder
  private var cloudStatusHeader: some View {
    if dynamicTypeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: 8) {
        cloudStatusTitle
        cloudStatusLabel
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    } else {
      HStack(alignment: .firstTextBaseline) {
        cloudStatusTitle
        Spacer()
        cloudStatusLabel
      }
    }
  }

  private var cloudStatusTitle: some View {
    Text(RootSceneCopy.privateICloud)
      .font(.title3.bold())
  }

  private var cloudStatusLabel: some View {
    Label(RootSceneCopy.preferenceOnly, systemImage: "icloud.slash")
      .font(.subheadline.bold())
  }

  private var deviceOnlyButton: some View {
    Button {
      useThisDeviceOnly?()
    } label: {
      Text(RootSceneCopy.useThisDeviceOnly)
        .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil)
    }
    .buttonStyle(.bordered)
    .tint(.primary)
    .disabled(useThisDeviceOnly == nil)
    .accessibilityIdentifier("dt.onboarding.device-only")
  }

  private var keepPrivateCloudButton: some View {
    Button {
      keepPrivateCloudEnabled?()
    } label: {
      Text(RootSceneCopy.rememberPrivateICloudPreference)
        .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil)
    }
    .buttonStyle(.borderedProminent)
    .tint(DownTimedInterfacePalette.lime)
    .foregroundStyle(.black)
    .disabled(keepPrivateCloudEnabled == nil)
    .accessibilityIdentifier("dt.onboarding.keep-sync")
  }

  private var cloudChoiceFootnote: some View {
    Text(RootSceneCopy.currentBehaviorDeviceOnly)
      .font(.footnote)
      .foregroundStyle(DownTimedInterfacePalette.supportingText)
  }
}

private struct OwnershipPrinciple: View {
  let title: String
  let description: String

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
        .font(.headline)
      Text(description)
        .foregroundStyle(DownTimedInterfacePalette.supportingText)
    }
  }
}

@MainActor
private struct LegacyLibraryReviewView: View {
  let memberNames: [String]
  let deleteAction: (() -> Void)?
  let keepClosedAction: (() -> Void)?
  @State private var isConfirmingDeletion = false

  var body: some View {
    BootstrapReviewContainer(
      title: RootSceneCopy.prereleaseLibraryFound,
      subtitle: RootSceneCopy.prereleaseDataCannotMigrate,
      systemImage: "externaldrive.badge.exclamationmark"
    ) {
      VStack(alignment: .leading, spacing: 12) {
        Text(RootSceneCopy.reviewedFiles)
          .font(.headline)
        ForEach(memberNames, id: \.self) { memberName in
          Label(memberName, systemImage: "doc")
            .textSelection(.enabled)
            .accessibilityLabel(RootSceneCopy.reviewedLibraryFile(memberName))
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding()
      .background(DownTimedInterfacePalette.subtleFill, in: .rect(cornerRadius: 12))

      Text(RootSceneCopy.keepingReviewedFilesDescription)
        .foregroundStyle(DownTimedInterfacePalette.supportingText)

      Button(RootSceneCopy.deleteReviewedTestLibrary, role: .destructive) {
        isConfirmingDeletion = true
      }
      .buttonStyle(.bordered)
      .tint(.primary)
      .disabled(deleteAction == nil)
      .accessibilityIdentifier("dt.store.legacy.delete")

      Button(RootSceneCopy.keepLibraryClosed) {
        keepClosedAction?()
      }
      .buttonStyle(.bordered)
      .tint(.primary)
      .disabled(keepClosedAction == nil)
      .accessibilityIdentifier("dt.store.legacy.keep-closed")
    }
    .confirmationDialog(
      RootSceneCopy.deleteReviewedLibraryConfirmation,
      isPresented: $isConfirmingDeletion,
      titleVisibility: .visible
    ) {
      Button(RootSceneCopy.deleteReviewedTestLibrary, role: .destructive) {
        deleteAction?()
      }
      Button(RootSceneCopy.keepLibraryClosed) {}
    } message: {
      Text(RootSceneCopy.deleteReviewedLibraryMessage)
    }
  }
}

@MainActor
private struct BootstrapUnavailableView: View {
  let title: String
  let systemImage: String
  let description: String
  let footnote: String
  let actionTitle: String
  let actionIdentifier: String
  let action: (() -> Void)?

  var body: some View {
    BootstrapReviewContainer(
      title: title,
      subtitle: description,
      systemImage: systemImage
    ) {
      Button(actionTitle) {
        action?()
      }
      .buttonStyle(.borderedProminent)
      .tint(DownTimedInterfacePalette.lime)
      .foregroundStyle(.black)
      .disabled(action == nil)
      .accessibilityIdentifier(actionIdentifier)
      Text(footnote)
        .font(.footnote)
        .foregroundStyle(DownTimedInterfacePalette.supportingText)
    }
  }
}

@MainActor
private struct MigrationRecoveryView: View {
  let phase: LocalLibraryMigrationRecoveryPhase
  let discardAction: (() -> Void)?
  let adoptAction: (() -> Void)?
  @State private var isConfirmingDiscard = false

  var body: some View {
    BootstrapReviewContainer(
      title: RootSceneCopy.libraryUpdateNeedsAttention,
      subtitle: statusDescription,
      systemImage: "arrow.triangle.2.circlepath.circle"
    ) {
      Text(RootSceneCopy.activeLibraryRemainsRecoverySource)
        .foregroundStyle(DownTimedInterfacePalette.supportingText)

      if canAdopt {
        Button(adoptButtonTitle) {
          adoptAction?()
        }
        .buttonStyle(.borderedProminent)
        .tint(DownTimedInterfacePalette.lime)
        .foregroundStyle(.black)
        .disabled(adoptAction == nil)
        .accessibilityIdentifier("dt.store.migration.adopt")
      }

      Button(discardButtonTitle, role: .destructive) {
        isConfirmingDiscard = true
      }
      .buttonStyle(.bordered)
      .tint(.primary)
      .disabled(discardAction == nil)
      .accessibilityIdentifier("dt.store.migration.discard")
    }
    .confirmationDialog(
      RootSceneCopy.discardInterruptedUpdateConfirmation,
      isPresented: $isConfirmingDiscard,
      titleVisibility: .visible
    ) {
      Button(discardButtonTitle, role: .destructive) {
        discardAction?()
      }
      Button(RootSceneCopy.keepLibraryClosed) {}
    } message: {
      Text(RootSceneCopy.discardInterruptedUpdateMessage)
    }
  }

  private var canAdopt: Bool {
    phase == .verified || phase == .adopting
  }

  private var statusDescription: String {
    switch phase {
    case .preparing:
      RootSceneCopy.updateStoppedBeforeVerification
    case .verified:
      RootSceneCopy.verifiedUpdateNotActive
    case .adopting:
      RootSceneCopy.stoppedWhileActivatingUpdate
    case .discarding:
      RootSceneCopy.stoppedWhileRemovingUpdate
    }
  }

  private var adoptButtonTitle: String {
    phase == .adopting
      ? RootSceneCopy.finishUsingVerifiedUpdate
      : RootSceneCopy.useVerifiedUpdate
  }

  private var discardButtonTitle: String {
    phase == .discarding
      ? RootSceneCopy.finishDiscardingUpdate
      : RootSceneCopy.discardInterruptedUpdate
  }
}

@MainActor
private struct GenerationRecoveryView: View {
  let activateAction: (() -> Void)?
  @State private var isConfirmingActivation = false

  var body: some View {
    BootstrapReviewContainer(
      title: RootSceneCopy.verifiedRecoveryAvailable,
      subtitle: RootSceneCopy.verifiedRecoveryDescription,
      systemImage: "arrow.counterclockwise.circle"
    ) {
      Text(RootSceneCopy.activatingRecoveryDescription)
        .foregroundStyle(DownTimedInterfacePalette.supportingText)

      Button(RootSceneCopy.activateRecoveryCopy) {
        isConfirmingActivation = true
      }
      .buttonStyle(.borderedProminent)
      .tint(DownTimedInterfacePalette.lime)
      .foregroundStyle(.black)
      .disabled(activateAction == nil)
      .accessibilityIdentifier("dt.store.generation.activate")
    }
    .confirmationDialog(
      RootSceneCopy.activateRecoveryConfirmation,
      isPresented: $isConfirmingActivation,
      titleVisibility: .visible
    ) {
      Button(RootSceneCopy.activateRecoveryCopy) {
        activateAction?()
      }
      Button(RootSceneCopy.keepLibraryClosed) {}
    } message: {
      Text(RootSceneCopy.activateRecoveryMessage)
    }
  }
}

private struct BootstrapReviewContainer<Content: View>: View {
  let title: String
  let subtitle: String
  let systemImage: String
  @ViewBuilder let content: Content
  @AccessibilityFocusState private var isHeadingFocused: Bool

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        Image(systemName: systemImage)
          .font(.system(size: 42))
          .accessibilityHidden(true)
        Text(title)
          .font(.largeTitle.bold())
          .accessibilityAddTraits(.isHeader)
          .accessibilityIdentifier("dt.bootstrap.heading")
          .accessibilityFocused($isHeadingFocused)
        Text(subtitle)
          .font(.title3)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)
        content
      }
      .frame(maxWidth: 680, alignment: .leading)
      .padding(.horizontal, 24)
      .padding(.vertical, 48)
      .frame(maxWidth: .infinity)
    }
    .background(DownTimedInterfacePalette.groupedBackground)
    .task {
      await Task.yield()
      isHeadingFocused = true
      AccessibilityNotification.ScreenChanged().post()
    }
  }
}

private enum RootSceneCopy {
  static let openingDownTimed = DownTimedLocalization.localized(.rootLaunchOpening)

  static let preparingYourLibrary = DownTimedLocalization.localized(.rootLaunchPreparingLibrary)

  static let libraryKeptClosed = DownTimedLocalization.localized(.bootstrapLegacyKeptClosedTitle)

  static let reviewedLibraryRemainsUnchanged = DownTimedLocalization.localized(
    .bootstrapLegacyKeptClosedDescription)

  static let unchangedFiles = DownTimedLocalization.localized(
    .bootstrapLegacyKeptClosedFilesHeading)

  static func unchangedLibraryFile(_ memberName: String) -> String {
    DownTimedLocalization.localized(.bootstrapLegacyKeptClosedFileAccessibility(memberName))
  }

  static let reviewAgain = DownTimedLocalization.localized(.bootstrapLegacyKeptClosedReviewAgain)

  static let downTimedIsLocked = DownTimedLocalization.localized(.bootstrapProtectedDataTitle)

  static let unlockDeviceDescription = DownTimedLocalization.localized(
    .bootstrapProtectedDataDescription)

  static let protectedDataFootnote = DownTimedLocalization.localized(
    .bootstrapProtectedDataFootnote)

  static let tryAgain = DownTimedLocalization.localized(.actionTryAgain)

  static let libraryUpdateRequired = DownTimedLocalization.localized(
    .bootstrapMigrationRequiredTitle)

  static let verifiedEarlierLibraryDescription = DownTimedLocalization.localized(
    .bootstrapMigrationRequiredDescription)

  static let updatePreparedSeparatelyFootnote = DownTimedLocalization.localized(
    .bootstrapMigrationRequiredFootnote)

  static let updateLibrary = DownTimedLocalization.localized(.bootstrapMigrationRequiredAction)

  static let privacyChoiceChanged = DownTimedLocalization.localized(
    .bootstrapFailurePrivacyChoiceChangedTitle)

  static let privacyChoiceNeedsAttention = DownTimedLocalization.localized(
    .bootstrapFailurePrivacyChoiceNeedsAttentionTitle)

  static let libraryCouldNotOpen = DownTimedLocalization.localized(
    .bootstrapFailureLibraryCouldNotOpenTitle)

  static let downTimedIsBusy = DownTimedLocalization.localized(
    .bootstrapFailureTemporarilyUnavailableTitle)

  static let anotherWindowChangedPrivacyChoice = DownTimedLocalization.localized(
    .bootstrapFailurePrivacyChoiceChangedMessage)

  static let privacyChoiceCouldNotBeVerified = DownTimedLocalization.localized(
    .bootstrapFailurePrivacyChoiceNeedsAttentionMessage)

  static let localLibraryCouldNotBeOpened = DownTimedLocalization.localized(
    .bootstrapFailureLibraryCouldNotOpenMessage)

  static let privacyChoiceTemporarilyUnavailable = DownTimedLocalization.localized(
    .bootstrapFailureTemporarilyUnavailableMessage)

  static let welcomeToDownTimed = DownTimedLocalization.localized(.onboardingOwnershipTitle)

  static let reviewYourPrivacyChoice = DownTimedLocalization.localized(
    .onboardingRepairTitle
  )

  static let savedChoiceCouldNotBeVerified = DownTimedLocalization.localized(
    .onboardingRepairSubtitle
  )

  static let libraryStaysClosedDuringRepair = DownTimedLocalization.localized(
    .onboardingRepairNoticeTitle
  )

  static let exactReceiptRepairDescription = DownTimedLocalization.localized(
    .onboardingRepairNoticeDescription
  )

  static let privateDowntimePlace = DownTimedLocalization.localized(.onboardingOwnershipSubtitle)

  static let yourLibraryBelongsToYou = DownTimedLocalization.localized(
    .onboardingOwnershipGroupTitle)

  static let localLibraryFirstDescription = DownTimedLocalization.localized(
    .onboardingOwnershipLocalFirstDescription)

  static let privateByDefault = DownTimedLocalization.localized(
    .onboardingOwnershipPrivateByDefaultTitle)

  static let privateByDefaultDescription = DownTimedLocalization.localized(
    .onboardingOwnershipPrivateByDefaultDescription)

  static let youKeepOwnership = DownTimedLocalization.localized(
    .onboardingOwnershipKeepOwnershipTitle)

  static let youKeepOwnershipDescription = DownTimedLocalization.localized(
    .onboardingOwnershipKeepOwnershipDescription)

  static let privateICloudPreference = DownTimedLocalization.localized(.onboardingCloudTitle)

  static let choosePrivacyPolicy = DownTimedLocalization.localized(.onboardingCloudSubtitle)

  static let preferenceDoesNotEnableSync = DownTimedLocalization.localized(
    .onboardingCloudPreferenceDescription)

  static let noDataUploaded = DownTimedLocalization.localized(.onboardingCloudNoUpload)

  static let noSignInRequired = DownTimedLocalization.localized(.onboardingOwnershipNoSignIn)

  static let continueAction = DownTimedLocalization.localized(.onboardingActionContinue)

  static let privateICloud = DownTimedLocalization.localized(.onboardingCloudStatusTitle)

  static let preferenceOnly = DownTimedLocalization.localized(.onboardingCloudStatusPreferenceOnly)

  static let useThisDeviceOnly = DownTimedLocalization.localized(.onboardingCloudActionDeviceOnly)

  static let rememberPrivateICloudPreference = DownTimedLocalization.localized(
    .onboardingCloudActionRememberPreference)

  static let currentBehaviorDeviceOnly = DownTimedLocalization.localized(
    .onboardingCloudCurrentBehavior)
}

extension RootSceneCopy {
  static let prereleaseLibraryFound = DownTimedLocalization.localized(.bootstrapLegacyReviewTitle)

  static let prereleaseDataCannotMigrate = DownTimedLocalization.localized(
    .bootstrapLegacyReviewDescription)

  static let reviewedFiles = DownTimedLocalization.localized(.bootstrapLegacyReviewFilesHeading)

  static func reviewedLibraryFile(_ memberName: String) -> String {
    DownTimedLocalization.localized(.bootstrapLegacyReviewFileAccessibility(memberName))
  }

  static let keepingReviewedFilesDescription = DownTimedLocalization.localized(
    .bootstrapLegacyReviewBehavior)

  static let deleteReviewedTestLibrary = DownTimedLocalization.localized(
    .bootstrapLegacyReviewActionDelete)

  static let keepLibraryClosed = DownTimedLocalization.localized(.bootstrapActionKeepLibraryClosed)

  static let deleteReviewedLibraryConfirmation = DownTimedLocalization.localized(
    .bootstrapLegacyReviewDeleteConfirmationTitle)

  static let deleteReviewedLibraryMessage = DownTimedLocalization.localized(
    .bootstrapLegacyReviewDeleteConfirmationMessage)

  static let libraryUpdateNeedsAttention = DownTimedLocalization.localized(
    .bootstrapMigrationRecoveryTitle)

  static let activeLibraryRemainsRecoverySource = DownTimedLocalization.localized(
    .bootstrapMigrationRecoveryDescription)

  static let discardInterruptedUpdateConfirmation = DownTimedLocalization.localized(
    .bootstrapMigrationRecoveryDiscardConfirmationTitle)

  static let discardInterruptedUpdateMessage = DownTimedLocalization.localized(
    .bootstrapMigrationRecoveryDiscardConfirmationMessage)

  static let updateStoppedBeforeVerification = DownTimedLocalization.localized(
    .bootstrapMigrationRecoveryStatusPreparing)

  static let verifiedUpdateNotActive = DownTimedLocalization.localized(
    .bootstrapMigrationRecoveryStatusVerified)

  static let stoppedWhileActivatingUpdate = DownTimedLocalization.localized(
    .bootstrapMigrationRecoveryStatusAdopting)

  static let stoppedWhileRemovingUpdate = DownTimedLocalization.localized(
    .bootstrapMigrationRecoveryStatusDiscarding)

  static let finishUsingVerifiedUpdate = DownTimedLocalization.localized(
    .bootstrapMigrationRecoveryActionFinishAdopting)

  static let useVerifiedUpdate = DownTimedLocalization.localized(
    .bootstrapMigrationRecoveryActionAdopt)

  static let finishDiscardingUpdate = DownTimedLocalization.localized(
    .bootstrapMigrationRecoveryActionFinishDiscarding)

  static let discardInterruptedUpdate = DownTimedLocalization.localized(
    .bootstrapMigrationRecoveryActionDiscard)

  static let verifiedRecoveryAvailable = DownTimedLocalization.localized(
    .bootstrapGenerationRecoveryTitle)

  static let verifiedRecoveryDescription = DownTimedLocalization.localized(
    .bootstrapGenerationRecoveryDescription)

  static let activatingRecoveryDescription = DownTimedLocalization.localized(
    .bootstrapGenerationRecoveryBehavior)

  static let activateRecoveryCopy = DownTimedLocalization.localized(
    .bootstrapGenerationRecoveryActionActivate)

  static let activateRecoveryConfirmation = DownTimedLocalization.localized(
    .bootstrapGenerationRecoveryConfirmationTitle)

  static let activateRecoveryMessage = DownTimedLocalization.localized(
    .bootstrapGenerationRecoveryConfirmationMessage)
}
