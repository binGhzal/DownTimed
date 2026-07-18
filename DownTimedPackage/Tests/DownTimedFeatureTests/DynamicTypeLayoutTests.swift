import SwiftUI
import Testing

@testable import DownTimedFeature

@MainActor
@Test func adaptiveStackChangesFromHorizontalToVerticalAtAccessibilitySizes() throws {
  let standardHeight = try renderedAdaptiveStackHeight(dynamicTypeSize: .xxxLarge)
  let accessibilityHeight = try renderedAdaptiveStackHeight(dynamicTypeSize: .accessibility1)

  #expect(standardHeight <= 24)
  #expect(accessibilityHeight >= 44)
}

@Test func dynamicTypeLineLimitsLiftOnlyAtAccessibilitySizes() {
  #expect(DownTimedDynamicTypeLayout.lineLimit(2, at: .xxxLarge) == 2)
  #expect(DownTimedDynamicTypeLayout.lineLimit(1, at: .large) == 1)
  #expect(DownTimedDynamicTypeLayout.lineLimit(2, at: .accessibility1) == nil)
  #expect(DownTimedDynamicTypeLayout.lineLimit(1, at: .accessibility5) == nil)
}

@Test func cancellingPileQueryDebouncePreventsTheCancelledQueryFromApplying() async {
  let task = Task {
    await PileQueryDebounce.shouldApply(
      searchChanged: true,
      delay: .seconds(30)
    )
  }

  task.cancel()

  #expect(await task.value == false)
}

@Test func unchangedPileSearchDoesNotWaitForTheDebounceDelay() async {
  let shouldApply = await PileQueryDebounce.shouldApply(
    searchChanged: false,
    delay: .seconds(30)
  )

  #expect(shouldApply)
}

@Test func changedPileSearchAppliesAfterTheDebounceCompletes() async {
  let shouldApply = await PileQueryDebounce.shouldApply(
    searchChanged: true,
    delay: .zero
  )

  #expect(shouldApply)
}

@MainActor
private func renderedAdaptiveStackHeight(dynamicTypeSize: DynamicTypeSize) throws -> Int {
  let content = DownTimedAdaptiveStack(
    horizontalAlignment: .center,
    horizontalSpacing: 8,
    verticalSpacing: 8
  ) {
    Rectangle()
      .frame(width: 80, height: 20)
    Rectangle()
      .frame(width: 80, height: 20)
  }
  .fixedSize()
  .environment(\.dynamicTypeSize, dynamicTypeSize)

  let renderer = ImageRenderer(content: content)
  renderer.scale = 1
  return try #require(renderer.cgImage).height
}
