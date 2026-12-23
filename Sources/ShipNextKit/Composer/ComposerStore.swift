import Foundation
import Observation

@MainActor @Observable
final class ComposerStore {
  let service: any FeedbackService
  var category: FeedbackCategory = .feature
  var title = ""
  var description = ""
  private(set) var isSubmitting = false
  private(set) var errorMessage: String?
  private var attemptedDraft: FeedbackDraft?
  private var idempotencyKey = UUID()

  init(service: any FeedbackService) { self.service = service }
  var isValid: Bool { (try? FeedbackDraft(title: title, description: description, category: category)) != nil }
  var hasUnsavedInput: Bool {
    !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      || !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  func submit() async -> FeatureRequest? {
    guard !isSubmitting else { return nil }
    errorMessage = nil
    do {
      let draft = try FeedbackDraft(title: title, description: description, category: category)
      if draft != attemptedDraft {
        idempotencyKey = UUID()
        attemptedDraft = draft
      }
      isSubmitting = true
      defer { isSubmitting = false }
      return try await service.submit(draft, idempotencyKey: idempotencyKey)
    } catch {
      if !(error is CancellationError), (error as? URLError)?.code != .cancelled {
        errorMessage = error.localizedDescription
      }
      return nil
    }
  }
}
