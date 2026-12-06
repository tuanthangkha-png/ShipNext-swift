#if os(iOS)
  import SwiftUI

  struct VoteButton: View {
    let request: FeatureRequest
    let isPending: Bool
    let tint: Color
    var expanded = false
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
      Button(action: action) {
        Group {
          if expanded {
            HStack(spacing: 10) {
              Image(systemName: "chevron.up").accessibilityHidden(true)
              Text(
                request.hasVoted
                  ? String(localized: "Upvoted", bundle: .module)
                  : String(localized: "Upvote", bundle: .module))
              Spacer(minLength: 8)
              Text(request.votesCount, format: .number)
            }
            .font(.headline)
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
          } else {
            VStack(spacing: 4) {
              Image(systemName: "chevron.up").accessibilityHidden(true)
              Text(request.votesCount, format: .number)
            }
            .font(.subheadline.weight(.semibold))
            .frame(minWidth: 54, minHeight: 60)
            .padding(.horizontal, dynamicTypeSize.isAccessibilitySize ? 8 : 0)
          }
        }
        .foregroundStyle(request.hasVoted ? tint : .secondary)
        .background(
          request.hasVoted ? tint.opacity(0.14) : ShipNextTheme.neutral, in: .rect(cornerRadius: 17)
        )
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .disabled(isPending)
      .accessibilityLabel(
        request.hasVoted
          ? String(localized: "Remove vote", bundle: .module)
          : String(localized: "Upvote", bundle: .module)
      )
      .accessibilityValue(Text("\(request.votesCount) votes", bundle: .module))
      .accessibilityHint(
        isPending ? String(localized: "Saving your vote", bundle: .module) : request.title
      )
      .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: request.hasVoted)
    }
  }
#endif
