#if os(iOS)
  import SwiftUI

  struct StatusFilters: View {
    let store: BoardStore
    let tint: Color

    var body: some View {
      ScrollView(.horizontal) {
        HStack(spacing: 8) {
          pill(title: String(localized: "All", bundle: .module), status: nil, count: store.allCount)
          ForEach(RequestStatus.allCases) { status in
            pill(title: status.title, status: status, count: store.statusCounts[status])
          }
        }
        .padding(.horizontal, 18)
      }
      // Keep the strip at its content height and override inherited vertical
      // bounce behavior. Only overflowing horizontal content should scroll.
      .fixedSize(horizontal: false, vertical: true)
      .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
      .scrollIndicators(.hidden)
      .padding(.vertical, 8)
    }

    private func pill(title: String, status: RequestStatus?, count: Int?) -> some View {
      let selected = store.selectedStatus == status
      let text = count.map { "\(title) (\($0.formatted()))" } ?? title
      return Button {
        store.selectStatus(status)
      } label: {
        Text(text)
          .font(.caption.weight(.medium))
          .foregroundStyle(selected ? Color.white : Color.primary)
          .padding(.horizontal, 14)
          .padding(.vertical, 7)
          .background(selected ? tint : ShipNextTheme.neutral, in: .capsule)
          .frame(minHeight: 44)
          .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(selected ? .isSelected : [])
    }
  }
#endif
