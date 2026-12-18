#if os(iOS) && DEBUG
  import SwiftUI

  private struct PreviewFeedbackService: FeedbackService {
    private var samples: [FeatureRequest] {
      [
        FeatureRequest(
          id: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!, title: "Export data",
          description:
            "Allow exporting all saved items as CSV or JSON so I can back up my progress.",
          status: .done, votesCount: 31, hasVoted: true, createdAt: .now.addingTimeInterval(-604800)
        ),
        FeatureRequest(
          id: UUID(uuidString: "00000000-0000-4000-8000-000000000002")!, title: "Widgets",
          description:
            "Home Screen widgets (small and medium sizes) to glance at daily progress right away without opening the app every morning. A Lock Screen circular widget would also be super handy.",
          status: .inProgress, votesCount: 24, hasVoted: true,
          createdAt: .now.addingTimeInterval(-172800)),
        FeatureRequest(
          id: UUID(uuidString: "00000000-0000-4000-8000-000000000003")!, title: "iCloud sync stalls",
          description: "Changes on my iPhone only appear on my iPad after restarting the app.",
          status: .planned, votesCount: 18, hasVoted: false,
          createdAt: .now.addingTimeInterval(-345600), category: .bug),
        FeatureRequest(
          id: UUID(uuidString: "00000000-0000-4000-8000-000000000004")!, title: "Face ID App Lock",
          description:
            "Optional Face ID or Touch ID lock on launch to keep my information private.",
          status: .pending, votesCount: 14, hasVoted: false,
          createdAt: .now.addingTimeInterval(-86400)),
        FeatureRequest(
          id: UUID(uuidString: "00000000-0000-4000-8000-000000000005")!, title: "Dark mode",
          description:
            "Currently follows system appearance only — would love an in-app preference.",
          status: .pending, votesCount: 9, hasVoted: false,
          createdAt: .now.addingTimeInterval(-18000)),
      ]
    }
    func requests(status: RequestStatus?, limit: Int, offset: Int) async throws -> FeedbackPage {
      let filtered = samples.filter { status == nil || $0.status == status }
      return FeedbackPage(
        items: Array(filtered.dropFirst(offset).prefix(limit)), total: filtered.count, limit: limit,
        offset: offset)
    }
    func submit(_ draft: FeedbackDraft, idempotencyKey: UUID) async throws -> FeatureRequest {
      FeatureRequest(
        id: idempotencyKey, title: draft.title, description: draft.description, status: .pending,
        votesCount: 0, hasVoted: false, createdAt: .now, category: draft.category)
    }
    func setVote(requestID: UUID, voted: Bool) async throws -> FeatureRequest {
      guard let item = samples.first(where: { $0.id == requestID }) else {
        throw ShipNextError.invalidResponse
      }
      return item.settingVote(voted)
    }
  }

  #Preview("Board · Light") {
    NavigationStack { ShipNextBoard(service: PreviewFeedbackService()) }.preferredColorScheme(
      .light)
  }
  #Preview("Board · Dark") {
    NavigationStack { ShipNextBoard(service: PreviewFeedbackService()) }.preferredColorScheme(.dark)
  }
  #Preview("Board · Large text") {
    NavigationStack { ShipNextBoard(service: PreviewFeedbackService()) }.environment(
      \.dynamicTypeSize, .accessibility3)
  }
#endif
