import Foundation

public enum ShipNextError: Error, Sendable, Equatable, LocalizedError {
  case configuration(String)
  case validation(String)
  case api(statusCode: Int, code: String, retryAfter: Int?)
  case network(URLError.Code)
  case invalidResponse

  public var errorDescription: String? {
    switch self {
    case .configuration(let message), .validation(let message): message
    case .network: String(localized: "Check your connection and try again.", bundle: .module)
    case .invalidResponse:
      String(
        localized: "The server returned an unexpected response. Please try again.", bundle: .module)
    case .api(_, let code, let retryAfter):
      switch code {
      case "free_feedback_limit_reached":
        String(
          localized:
            "This app has reached its feedback limit. You can still browse and vote on requests.",
          bundle: .module)
      case "bundle_id_mismatch":
        String(
          localized:
            "This app’s Bundle ID does not match its ShipNext project. Please contact the developer.",
          bundle: .module)
      case "invalid_project_key":
        String(
          localized: "ShipNext is not configured correctly. Please contact the developer.",
          bundle: .module)
      case "request_not_found":
        String(
          localized: "This request is no longer available. Pull to refresh the board.",
          bundle: .module)
      case "idempotency_key_conflict":
        String(
          localized:
            "This submission conflicts with an earlier attempt. Please close the form and try again.",
          bundle: .module)
      case "rate_limit_exceeded":
        if let retryAfter {
          if retryAfter == 1 {
            String(
              localized: "Too many requests. Try again in 1 second.", bundle: .module)
          } else {
            String(
              format: String(
                localized: "Too many requests. Try again in %lld seconds.", bundle: .module),
              Int64(retryAfter))
          }
        } else {
          String(
            localized: "Too many requests. Please wait a moment and try again.", bundle: .module)
        }
      case "validation_error", "invalid_voter_id", "body_too_large":
        String(localized: "Please check your input and try again.", bundle: .module)
      default:
        String(localized: "Could not complete the request. Please try again.", bundle: .module)
      }
    }
  }
}
