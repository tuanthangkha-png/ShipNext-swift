#if os(iOS)
  import SwiftUI

  /// Self-contained navigation for a sheet or a dedicated tab. Use ShipNextBoard in an existing stack.
  @MainActor
  public struct ShipNextView: View {
    private let client: ShipNextClient
    private let tint: Color
    private let showsCloseButton: Bool
    @Environment(\.dismiss) private var dismiss

    public init(client: ShipNextClient, tint: Color = .blue, showsCloseButton: Bool = false) {
      self.client = client
      self.tint = tint
      self.showsCloseButton = showsCloseButton
    }

    public var body: some View {
      NavigationStack {
        ShipNextBoard(client: client, tint: tint)
          .toolbar {
            if showsCloseButton {
              ToolbarItem(placement: .topBarLeading) {
                Button {
                  dismiss()
                } label: {
                  Label {
                    Text("Close", bundle: .module)
                  } icon: {
                    Image(systemName: "xmark")
                  }
                }
              }
            }
          }
      }
      .tint(tint)
    }
  }
#endif
