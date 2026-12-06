#if os(iOS)
  import SwiftUI

  struct RequestRoute: Hashable { let id: UUID }

  struct RequestRow: View {
    let request: FeatureRequest
    let isPending: Bool
    let tint: Color
    let vote: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: 16) {
          link
          VoteButton(
            request: request, isPending: isPending, tint: tint, expanded: true, action: vote)
        }
        .padding(18)
      } else {
        HStack(spacing: 12) {
          link
          VoteButton(request: request, isPending: isPending, tint: tint, action: vote)
        }
        .padding(18)
      }
    }

    private var link: some View {
      NavigationLink(value: RequestRoute(id: request.id)) {
        HStack(spacing: 8) {
          VStack(alignment: .leading, spacing: 8) {
            Text(request.title)
              .font(.headline)
              .foregroundStyle(.primary)
              .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
            Text(request.description)
              .font(.subheadline)
              .foregroundStyle(.secondary)
              .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2)
            RequestMetadata(request: request).padding(.top, 6)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityElement(children: .combine)
      .accessibilityHint(Text("Read full request", bundle: .module))
    }
  }
#endif
