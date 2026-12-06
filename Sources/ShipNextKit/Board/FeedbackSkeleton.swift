#if os(iOS)
  import SwiftUI

  /// Noninteractive placeholders matching the board's grouped request cards.
  struct FeedbackSkeleton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBright = false
    @ScaledMetric(relativeTo: .body) private var rowHeight = 128

    var body: some View {
      VStack(spacing: 0) {
        ForEach(0..<5) { index in
          HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
              bar(width: index.isMultiple(of: 2) ? 0.65 : 0.45, height: 17)
              bar(width: 1, height: 12)
              bar(width: 0.8, height: 12)
              bar(width: 0.5, height: 10).padding(.top, 5)
            }
            RoundedRectangle(cornerRadius: 17)
              .fill(.primary.opacity(0.08))
              .frame(width: 54, height: 60)
          }
          .padding(18)
          .frame(minHeight: rowHeight)
          if index < 4 { Divider().padding(.leading, 18) }
        }
      }
      .opacity(reduceMotion || isBright ? 1 : 0.5)
      .animation(
        reduceMotion ? nil : .easeInOut(duration: 1).repeatForever(autoreverses: true),
        value: isBright
      )
      .onAppear { isBright = true }
      .background(ShipNextTheme.card, in: .rect(cornerRadius: 24))
      .allowsHitTesting(false)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text("Loading requests", bundle: .module))
    }

    private func bar(width fraction: CGFloat, height: CGFloat) -> some View {
      GeometryReader { geometry in
        RoundedRectangle(cornerRadius: 5)
          .fill(.primary.opacity(0.08))
          .frame(width: geometry.size.width * fraction)
      }
      .frame(height: height)
    }
  }

  #if DEBUG
    #Preview("Loading · Light") {
      FeedbackSkeleton().padding().background(ShipNextTheme.background)
    }
    #Preview("Loading · Dark") {
      FeedbackSkeleton().padding().background(ShipNextTheme.background).preferredColorScheme(.dark)
    }
  #endif
#endif
