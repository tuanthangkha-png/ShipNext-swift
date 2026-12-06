#if os(iOS)
  import SwiftUI

  struct RequestDetail: View {
    let id: UUID
    let store: BoardStore
    let tint: Color

    var body: some View {
      ScrollView {
        if let request = store.request(id) {
          VStack(alignment: .leading, spacing: 24) {
            RequestMetadata(request: request)
            Text(request.title)
              .font(.title2.bold())
              .accessibilityAddTraits(.isHeader)
            Text(request.description)
              .font(.body)
              .foregroundStyle(.secondary)
              .lineSpacing(6)
              .textSelection(.enabled)
              .frame(maxWidth: .infinity, alignment: .leading)
            Divider()
            VoteButton(
              request: request, isPending: store.pendingVotes.contains(id), tint: tint,
              expanded: true
            ) {
              Task { await store.toggleVote(id) }
            }
          }
          .padding(22)
          .background(ShipNextTheme.card, in: .rect(cornerRadius: 26))
          .padding(.horizontal, 18)
          .padding(.top, 24)
          .frame(maxWidth: 680)
          .frame(maxWidth: .infinity)
        }
      }
      .background(ShipNextTheme.background)
      .navigationTitle(Text("Request", bundle: .module))
      .navigationBarTitleDisplayMode(.inline)
    }
  }
#endif
