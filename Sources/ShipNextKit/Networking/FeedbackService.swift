import Foundation

/// Implement this protocol to supply a custom transport/backend to the built-in board.
public protocol FeedbackService: Sendable {
  func requests(status: RequestStatus?, limit: Int, offset: Int) async throws -> FeedbackPage
  func submit(_ draft: FeedbackDraft, idempotencyKey: UUID) async throws -> FeatureRequest
  func setVote(requestID: UUID, voted: Bool) async throws -> FeatureRequest
}
