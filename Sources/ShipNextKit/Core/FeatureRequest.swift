import Foundation

public struct FeatureRequest: Codable, Identifiable, Sendable, Hashable {
  public let id: UUID
  public let title: String
  public let description: String
  public let status: RequestStatus
  public let votesCount: Int
  public let hasVoted: Bool
  public let createdAt: Date

  public init(
    id: UUID, title: String, description: String, status: RequestStatus,
    votesCount: Int, hasVoted: Bool, createdAt: Date
  ) {
    self.id = id
    self.title = title
    self.description = description
    self.status = status
    self.votesCount = votesCount
    self.hasVoted = hasVoted
    self.createdAt = createdAt
  }

  enum CodingKeys: String, CodingKey {
    case id, title, description, status, hasVoted
    case votesCount = "votes_count"
    case createdAt = "created_at"
  }

  func settingVote(_ voted: Bool) -> Self {
    Self(
      id: id, title: title, description: description, status: status,
      votesCount: max(0, votesCount + (voted == hasVoted ? 0 : voted ? 1 : -1)),
      hasVoted: voted, createdAt: createdAt)
  }
}
