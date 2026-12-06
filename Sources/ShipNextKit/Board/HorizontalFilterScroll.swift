#if os(iOS)
  import SwiftUI
  import UIKit

  /// A strictly horizontal scroll surface, isolated from host scroll/bounce settings.
  struct HorizontalFilterScroll<Content: View>: UIViewRepresentable {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
      self.content = content()
    }

    func makeCoordinator() -> Coordinator { Coordinator(content: content) }

    func makeUIView(context: Context) -> UIScrollView {
      let scroll = UIScrollView()
      scroll.showsHorizontalScrollIndicator = false
      scroll.showsVerticalScrollIndicator = false
      scroll.alwaysBounceHorizontal = false
      scroll.alwaysBounceVertical = false
      scroll.bounces = false
      scroll.isDirectionalLockEnabled = true
      scroll.contentInsetAdjustmentBehavior = .never
      scroll.delegate = context.coordinator
      let hosted = context.coordinator.host.view!
      hosted.backgroundColor = .clear
      hosted.translatesAutoresizingMaskIntoConstraints = false
      scroll.addSubview(hosted)
      NSLayoutConstraint.activate([
        hosted.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
        hosted.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
        hosted.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
        hosted.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
        // The content can grow horizontally, but never has a vertical scroll range.
        hosted.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
      ])
      return scroll
    }

    func updateUIView(_ scroll: UIScrollView, context: Context) {
      context.coordinator.host.rootView = content
      context.coordinator.host.view.invalidateIntrinsicContentSize()
    }

    func sizeThatFits(
      _ proposal: ProposedViewSize, uiView: UIScrollView, context: Context
    ) -> CGSize? {
      let ideal = context.coordinator.host.sizeThatFits(
        in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
      )
      return CGSize(width: proposal.width ?? ideal.width, height: ideal.height)
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
      let host: UIHostingController<Content>

      init(content: Content) {
        host = UIHostingController(rootView: content)
        host.sizingOptions = .intrinsicContentSize
      }

      func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView.contentOffset.y != 0 {
          scrollView.contentOffset.y = 0
        }
      }
    }
  }
#endif
