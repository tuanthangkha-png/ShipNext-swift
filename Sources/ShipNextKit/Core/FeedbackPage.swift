import Foundation

public struct FeedbackPage: Codable, Sendable, Equatable {
  public let items: [FeatureRequest]
  public let total: Int
  public let limit: Int
  public let offset: Int

  public init(items: [FeatureRequest], total: Int, limit: Int, offset: Int) {
    self.items = items
    self.total = total
    self.limit = limit
    self.offset = offset
  }
}
