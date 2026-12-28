import Foundation

public struct FeatureRequest: Codable, Identifiable, Sendable, Hashable {
  public let id: UUID
  public let title: String
  public let description: String
  public let category: FeedbackCategory
  public let status: RequestStatus
  public let votesCount: Int
  public let hasVoted: Bool
  public let createdAt: Date

  public init(
    id: UUID, title: String, description: String, status: RequestStatus,
    votesCount: Int, hasVoted: Bool, createdAt: Date, category: FeedbackCategory = .feature
  ) {
    self.id = id
    self.title = title
    self.description = description
    self.status = status
    self.category = category
    self.votesCount = votesCount
    self.hasVoted = hasVoted
    self.createdAt = createdAt
  }

  enum CodingKeys: String, CodingKey {
    case id, title, description, status, hasVoted, category
    case votesCount = "votes_count"
    case createdAt = "created_at"
  }

  public init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    try self.init(
      id: values.decode(UUID.self, forKey: .id),
      title: values.decode(String.self, forKey: .title),
      description: values.decode(String.self, forKey: .description),
      status: values.decode(RequestStatus.self, forKey: .status),
      votesCount: values.decode(Int.self, forKey: .votesCount),
      hasVoted: values.decode(Bool.self, forKey: .hasVoted),
      createdAt: values.decode(Date.self, forKey: .createdAt),
      category: values.decodeIfPresent(FeedbackCategory.self, forKey: .category) ?? .feature)
  }

  func confirmingVote(for requestID: UUID, voted: Bool) throws -> Self {
    guard id == requestID, hasVoted == voted else { throw ShipNextError.invalidResponse }
    return self
  }

  func settingVote(_ voted: Bool) -> Self {
    Self(
      id: id, title: title, description: description, status: status,
      votesCount: max(0, votesCount + (voted == hasVoted ? 0 : voted ? 1 : -1)),
      hasVoted: voted, createdAt: createdAt, category: category)
  }
}
