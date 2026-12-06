import Foundation

public enum RequestStatus: String, Codable, Sendable, CaseIterable, Identifiable {
  case pending
  case planned
  case inProgress = "in_progress"
  case done

  public var id: String { rawValue }
  public var title: String {
    switch self {
    case .pending: String(localized: "Pending", bundle: .module)
    case .planned: String(localized: "Planned", bundle: .module)
    case .inProgress: String(localized: "In Progress", bundle: .module)
    case .done: String(localized: "Done", bundle: .module)
    }
  }
}
