#if os(iOS)
  import SwiftUI

  /// Self-contained navigation for a sheet or a dedicated tab. Use ShipNextBoard in an existing stack.
  @MainActor
  public struct ShipNextView: View {
    private let service: any FeedbackService
    private let tint: Color
    private let showsCloseButton: Bool
    @Environment(\.dismiss) private var dismiss

    public init(client: ShipNextClient, tint: Color = .blue, showsCloseButton: Bool = false) {
      self.init(service: client, tint: tint, showsCloseButton: showsCloseButton)
    }

    /// Use a custom FeedbackService for previews or a host-provided API adapter.
    public init(service: any FeedbackService, tint: Color = .blue, showsCloseButton: Bool = false) {
      self.service = service
      self.tint = tint
      self.showsCloseButton = showsCloseButton
    }

    public var body: some View {
      NavigationStack {
        ShipNextBoard(service: service, tint: tint)
          .toolbar {
            if showsCloseButton {
              ToolbarItem(placement: .cancellationAction) {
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
