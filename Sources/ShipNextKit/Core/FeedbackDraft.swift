import Foundation

public struct FeedbackDraft: Encodable, Sendable, Equatable {
  public let category: FeedbackCategory
  public let title: String
  public let description: String

  public init(title: String, description: String, category: FeedbackCategory = .feature) throws {
    let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
    let description = description.trimmingCharacters(in: .whitespacesAndNewlines)
    guard (1...120).contains(title.unicodeScalars.count), !title.contains("\0") else {
      throw ShipNextError.validation(
        String(localized: "Enter a title between 1 and 120 characters.", bundle: .module))
    }
    guard (1...5000).contains(description.unicodeScalars.count), !description.contains("\0") else {
      throw ShipNextError.validation(
        String(localized: "Enter a description between 1 and 5,000 characters.", bundle: .module))
    }
    self.category = category
    self.title = title
    self.description = description
  }
}
