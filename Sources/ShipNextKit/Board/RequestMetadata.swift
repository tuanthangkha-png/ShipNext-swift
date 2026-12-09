#if os(iOS)
  import SwiftUI

  struct RequestMetadata: View {
    let request: FeatureRequest
    @Environment(\.colorScheme) private var scheme

    var body: some View {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 8) {
          status
          date
        }
        VStack(alignment: .leading, spacing: 6) {
          status
          date
        }
      }
      .font(.caption)
      .accessibilityElement(children: .combine)
    }

    private var status: some View {
      Label {
        Text(request.status.titleKey, bundle: .module)
      } icon: {
        Image(systemName: request.status.symbol)
      }
        .fontWeight(.semibold)
        .foregroundStyle(request.status.color(in: scheme))
        .fixedSize(horizontal: true, vertical: false)
    }

    private var date: some View {
      HStack(spacing: 6) {
        Text("·").accessibilityHidden(true)
        Text(request.createdAt, format: .relative(presentation: .numeric))
      }
      .foregroundStyle(.secondary)
    }
  }
#endif
