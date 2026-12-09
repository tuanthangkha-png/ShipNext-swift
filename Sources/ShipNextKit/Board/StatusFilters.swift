#if os(iOS)
  import SwiftUI

  struct StatusFilters: View {
    let store: BoardStore
    let tint: Color

    var body: some View {
      HorizontalFilterScroll {
        HStack(spacing: 8) {
          pill(titleKey: "All", status: nil, count: store.allCount)
          ForEach(RequestStatus.allCases) { status in
            pill(titleKey: status.titleKey, status: status, count: store.statusCounts[status])
          }
        }
        .padding(.horizontal, 18)
      }
      .padding(.vertical, 8)
    }

    private func pill(titleKey: LocalizedStringKey, status: RequestStatus?, count: Int?) -> some View {
      let selected = store.selectedStatus == status
      return Button {
        store.selectStatus(status)
      } label: {
        Group {
          if let count {
            Text("\(Text(titleKey, bundle: .module)) (\(count.formatted()))")
          } else {
            Text(titleKey, bundle: .module)
          }
        }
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
