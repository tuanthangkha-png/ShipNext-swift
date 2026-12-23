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

#if canImport(SwiftUI)
  import SwiftUI

  extension FeedbackCategory {
    var titleKey: LocalizedStringKey {
      switch self {
      case .feature: "Feature"
      case .bug: "Bug"
      case .other: "Other"
      }
    }
  }
#endif
