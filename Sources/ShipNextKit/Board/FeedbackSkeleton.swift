#if os(iOS)
  import SwiftUI

  /// Noninteractive placeholders matching the board's grouped request cards.
  struct FeedbackSkeleton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBright = false
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 128
    @ScaledMetric(relativeTo: .headline) private var titleBarHeight: CGFloat = 17
    @ScaledMetric(relativeTo: .subheadline) private var bodyBarHeight: CGFloat = 12
    @ScaledMetric(relativeTo: .caption) private var metaBarHeight: CGFloat = 10

    var body: some View {
      VStack(spacing: 0) {
        ForEach(0..<5, id: \.self) { index in
          HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
              bar(width: index.isMultiple(of: 2) ? 0.65 : 0.45, height: titleBarHeight)
              bar(width: 1, height: bodyBarHeight)
              bar(width: 0.8, height: bodyBarHeight)
              bar(width: 0.5, height: metaBarHeight).padding(.top, 5)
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
      .task(id: reduceMotion) {
        var instant = Transaction()
        instant.disablesAnimations = true
        if reduceMotion {
          withTransaction(instant) { isBright = true }
          return
        }
        withTransaction(instant) { isBright = false }
        await Task.yield()
        guard !Task.isCancelled else { return }
        withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) {
          isBright = true
        }
      }
      .background(ShipNextTheme.card, in: .rect(cornerRadius: 24))
      .allowsHitTesting(false)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text("Loading requests", bundle: .module))
    }

    private func bar(width fraction: CGFloat, height: CGFloat) -> some View {
      FractionalWidth(fraction: fraction) {
        RoundedRectangle(cornerRadius: 5)
          .fill(.primary.opacity(0.08))
          .frame(height: height)
      }
    }
  }

  private struct FractionalWidth: Layout {
    let fraction: CGFloat

    func sizeThatFits(
      proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) -> CGSize {
      let width = proposal.width ?? 200
      let childWidth = max(0, width * fraction)
      let height =
        subviews.first?.sizeThatFits(.init(width: childWidth, height: proposal.height)).height ?? 0
      return CGSize(width: width, height: height)
    }

    func placeSubviews(
      in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
      guard let subview = subviews.first else { return }
      let childWidth = max(0, bounds.width * fraction)
      subview.place(
        at: CGPoint(x: bounds.minX, y: bounds.minY),
        anchor: .topLeading,
        proposal: ProposedViewSize(width: childWidth, height: bounds.height)
      )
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
