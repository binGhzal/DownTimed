import DownTimedApplication
import DownTimedDomain
import Observation

/// Scene-local presentation state for the Pile.
///
/// Library navigation can change between a compact stack and an iPad split
/// view as a window is resized. Keeping this model above that composition
/// boundary preserves the user's query, scroll position, and already loaded
/// page instead of treating a size-class change like a new visit.
@MainActor
@Observable
final class PilePresentationModel {
  let store: PileFeatureStore
  var searchText = ""
  var isSearchPresented = false
  var isFilingBehaviorPresented = false
  var selectedKinds: Set<ContentKind> = []
  var sort = PileSort.manual
  var scrollAnchor: PileEntryID?

  init(service: any PileQuerying) {
    store = PileFeatureStore(service: service)
  }
}

/// Retains one Pile presentation per app scene.
///
/// `AppEnvironment` is immutable for a scene generation, so the first service
/// resolved by this cache remains authoritative until the scene is rebuilt.
@MainActor
final class PilePresentationCache {
  private var retainedModel: PilePresentationModel?

  func model(for service: any PileQuerying) -> PilePresentationModel {
    if let retainedModel { return retainedModel }
    let model = PilePresentationModel(service: service)
    retainedModel = model
    return model
  }
}
