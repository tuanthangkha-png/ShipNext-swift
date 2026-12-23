#if os(iOS)
  import SwiftUI

  struct VoteButton: View {
    let request: FeatureRequest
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
              Text(request.hasVoted ? "Upvoted" : "Upvote", bundle: .module)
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
        .foregroundStyle(request.hasVoted ? .primary : .secondary)
        .background(
          request.hasVoted ? tint.opacity(0.12) : ShipNextTheme.neutral, in: .rect(cornerRadius: 17)
        )
        .overlay {
          if request.hasVoted {
            RoundedRectangle(cornerRadius: 17)
              .strokeBorder(tint, lineWidth: 1.5)
          }
        }
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(Text(request.hasVoted ? "Remove vote" : "Upvote", bundle: .module))
      .accessibilityValue(
        request.votesCount == 1
          ? Text("1 vote", bundle: .module)
          : Text("\(request.votesCount) votes", bundle: .module)
      )
      .accessibilityHint(request.title)
      .accessibilityAddTraits(request.hasVoted ? .isSelected : [])
      .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: request.hasVoted)
    }
  }
#endif
