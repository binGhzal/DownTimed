import Foundation

public actor TrackerInvalidationHub {
  private struct Subscriber {
    let excludedSourceID: UUID
    let continuation: AsyncStream<Event>.Continuation
  }

  struct Event: Equatable, Sendable {
    let revision: UInt64
    let sourceID: UUID
  }

  struct Subscription: Sendable {
    let events: AsyncStream<Event>
  }

  private var subscribers: [UUID: Subscriber] = [:]
  private var revision: UInt64 = 0

  public init() {}

  func subscribe(excluding sourceID: UUID) -> Subscription {
    let subscriptionID = UUID()
    let (events, continuation) = AsyncStream<Event>.makeStream(
      bufferingPolicy: .bufferingNewest(1)
    )
    subscribers[subscriptionID] = Subscriber(
      excludedSourceID: sourceID,
      continuation: continuation
    )
    continuation.onTermination = { [weak self] _ in
      Task {
        await self?.removeSubscription(id: subscriptionID)
      }
    }
    return Subscription(events: events)
  }

  func invalidate(sourceID: UUID) {
    revision &+= 1
    let event = Event(revision: revision, sourceID: sourceID)
    for subscriber in subscribers.values where subscriber.excludedSourceID != sourceID {
      subscriber.continuation.yield(event)
    }
  }

  func activeSubscriptionCount() -> Int {
    subscribers.count
  }

  private func removeSubscription(id: UUID) {
    subscribers[id] = nil
  }
}
