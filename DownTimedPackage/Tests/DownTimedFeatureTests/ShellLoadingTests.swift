import Foundation
import Testing

@testable import DownTimedFeature

@Test func shellIgnoresCancellationAndRedactsInternalFailureText() {
  #expect(ShellLoadFailure.message(for: CancellationError()) == nil)
  #expect(
    ShellLoadFailure.message(for: SensitiveFixtureError())
      == "Your local library couldn’t be loaded. Try again."
  )
}

private struct SensitiveFixtureError: LocalizedError {
  var errorDescription: String? {
    "private diagnostic payload"
  }
}
