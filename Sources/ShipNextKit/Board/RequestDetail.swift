#if os(iOS)
  import SwiftUI

  struct RequestDetail: View {
    let id: UUID
    let store: BoardStore
    let tint: Color

    var body: some View {
      Group {
        if let request = store.request(id) {
          ScrollView {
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
              VoteButton(request: request, tint: tint, expanded: true) {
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
        } else {
          ContentUnavailableView {
            Label {
              Text("Request unavailable", bundle: .module)
            } icon: {
              Image(systemName: "doc.questionmark")
            }
          } description: {
            Text(
              "This request is no longer available. Pull to refresh the board.",
              bundle: .module
            )
          }
        }
      }
      .background(ShipNextTheme.background)
      .navigationTitle(Text("Request", bundle: .module))
      .navigationBarTitleDisplayMode(.inline)
    }
  }
#endif
