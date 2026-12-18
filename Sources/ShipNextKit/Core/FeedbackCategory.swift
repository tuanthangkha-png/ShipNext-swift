import Foundation

public enum FeedbackCategory: String, Codable, Sendable, CaseIterable, Identifiable {
  case feature, bug, other

  public var id: String { rawValue }

  public var title: String {
    switch self {
    case .feature: String(localized: "Feature", bundle: .module)
    case .bug: String(localized: "Bug", bundle: .module)
    case .other: String(localized: "Other", bundle: .module)
    }
  }
}
