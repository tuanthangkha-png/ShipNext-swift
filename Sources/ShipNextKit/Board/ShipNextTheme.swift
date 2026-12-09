#if os(iOS)
  import SwiftUI

  enum ShipNextTheme {
    static var background: Color { Color(.systemGroupedBackground) }
    static var card: Color { Color(.secondarySystemGroupedBackground) }
    static var neutral: Color { Color(.tertiarySystemFill) }
  }

  extension RequestStatus {
    var titleKey: LocalizedStringKey {
      switch self {
      case .pending: "Pending"
      case .planned: "Planned"
      case .inProgress: "In Progress"
      case .done: "Done"
      }
    }

    var symbol: String {
      switch self {
      case .pending: "clock"
      case .planned: "calendar"
      case .inProgress: "clock.arrow.circlepath"
      case .done: "checkmark.circle.fill"
      }
    }

    func color(in scheme: ColorScheme) -> Color {
      switch self {
      case .pending: .secondary
      case .planned:
        scheme == .dark
          ? Color(red: 0.2, green: 0.65, blue: 1) : Color(red: 0, green: 0.36, blue: 0.76)
      case .inProgress: scheme == .dark ? .orange : Color(red: 0.65, green: 0.34, blue: 0)
      case .done: scheme == .dark ? .green : Color(red: 0.12, green: 0.48, blue: 0.23)
      }
    }
  }
#endif
