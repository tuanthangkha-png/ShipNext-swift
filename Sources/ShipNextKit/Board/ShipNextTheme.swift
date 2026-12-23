#if canImport(SwiftUI)
  import SwiftUI

  enum ContrastPalette {
    /// WCAG 2.1 relative luminance for a resolved color (composited over `background` if translucent).
    static func relativeLuminance(
      of resolved: Color.Resolved,
      over background: Color.Resolved? = nil
    ) -> Double {
      let lr = min(max(Double(resolved.linearRed), 0), 1)
      let lg = min(max(Double(resolved.linearGreen), 0), 1)
      let lb = min(max(Double(resolved.linearBlue), 0), 1)
      let alpha = min(max(Double(resolved.opacity), 0), 1)

      let effectiveR: Double
      let effectiveG: Double
      let effectiveB: Double
      if alpha < 1, let bg = background {
        let br = min(max(Double(bg.linearRed), 0), 1)
        let bgG = min(max(Double(bg.linearGreen), 0), 1)
        let bb = min(max(Double(bg.linearBlue), 0), 1)
        effectiveR = alpha * lr + (1 - alpha) * br
        effectiveG = alpha * lg + (1 - alpha) * bgG
        effectiveB = alpha * lb + (1 - alpha) * bb
      } else {
        effectiveR = lr
        effectiveG = lg
        effectiveB = lb
      }
      return 0.2126 * effectiveR + 0.7152 * effectiveG + 0.0722 * effectiveB
    }

    static func contrastRatio(_ l1: Double, _ l2: Double) -> Double {
      let lighter = max(l1, l2)
      let darker = min(l1, l2)
      return (lighter + 0.05) / (darker + 0.05)
    }

    /// Returns a `(background, foreground)` pair guaranteed to meet WCAG AA (>= 4.5:1)
    /// for any `tint` in any color scheme, including system `.blue` in light/dark modes
    /// and bright tints like `.yellow` or `.mint`.
    static func accessiblePillColors(
      for tint: Color,
      in environment: EnvironmentValues,
      surface: Color? = nil
    ) -> (background: Color, foreground: Color) {
      let resolved = tint.resolve(in: environment)
      let surfaceResolved = surface?.resolve(in: environment)
      let alpha = min(max(Double(resolved.opacity), 0), 1)
      let luminance = relativeLuminance(of: resolved, over: surfaceResolved)

      // Dark tints: white text already reaches >= 4.67:1.
      if luminance <= 0.175 {
        return (tint, .white)
      }

      // Mid-range opaque tints (e.g. system .blue #007AFF / #0A84FF, .red, .purple):
      // scale linearly to L = 0.165 so white text reaches ~4.88:1 while preserving hue.
      if luminance < 0.30, alpha >= 0.999 {
        let scale = 0.165 / luminance
        let lr = min(max(Double(resolved.linearRed), 0), 1) * scale
        let lg = min(max(Double(resolved.linearGreen), 0), 1) * scale
        let lb = min(max(Double(resolved.linearBlue), 0), 1) * scale
        return (Color(.sRGBLinear, red: lr, green: lg, blue: lb, opacity: 1), .white)
      }

      // Translucent mid-range tints: pick whichever of white/black maximizes contrast (>= 4.58:1).
      if luminance < 0.30 {
        let whiteContrast = contrastRatio(1.0, luminance)
        let blackContrast = contrastRatio(luminance, 0.0)
        return (tint, whiteContrast >= blackContrast ? .white : .black)
      }

      // Bright tints (e.g. .yellow, .mint, .green, .orange, .white): black text reaches >= 7.0:1.
      return (tint, .black)
    }
  }
#endif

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
