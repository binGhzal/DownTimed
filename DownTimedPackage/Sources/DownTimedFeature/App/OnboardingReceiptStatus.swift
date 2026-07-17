import DownTimedDomain

public enum OnboardingReceiptStatus: Equatable, Sendable {
  case missing
  case completed(privateCloudChoice: PrivateCloudOnboardingChoice)
}
