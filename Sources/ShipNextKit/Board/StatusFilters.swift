#if os(iOS)
  import SwiftUI

  struct StatusFilters: View {
    let store: BoardStore
    let tint: Color
    @Environment(\.self) private var environment

    var body: some View {
      let counts = store.statusCounts
      let selectedColors = ContrastPalette.accessiblePillColors(
        for: tint, in: environment, surface: ShipNextTheme.background)
      ScrollView(.horizontal) {
        HStack(spacing: 8) {
          pill(titleKey: "All", status: nil, count: store.allCount, selectedColors: selectedColors)
          ForEach(RequestStatus.allCases) { status in
            pill(
              titleKey: status.titleKey, status: status, count: counts[status],
              selectedColors: selectedColors)
          }
        }
        .padding(.horizontal, 18)
      }
      .scrollIndicators(.hidden)
      .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
      .fixedSize(horizontal: false, vertical: true)
      .padding(.vertical, 8)
    }

    private func pill(
      titleKey: LocalizedStringKey,
      status: RequestStatus?,
      count: Int?,
      selectedColors: (background: Color, foreground: Color)
    ) -> some View {
      let selected = store.selectedStatus == status
      return Button {
        store.selectStatus(status)
      } label: {
        Group {
          if let count {
            Text("\(Text(titleKey, bundle: .module)) (\(Text(count, format: .number)))")
          } else {
            Text(titleKey, bundle: .module)
          }
        }
        .font(.caption.weight(selected ? .bold : .medium))
        .foregroundStyle(selected ? selectedColors.foreground : Color.primary)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(selected ? selectedColors.background : ShipNextTheme.neutral, in: .capsule)
        .frame(minHeight: 44)
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(selected ? .isSelected : [])
    }
  }
#endif
