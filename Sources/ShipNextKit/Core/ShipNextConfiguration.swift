import Foundation

/// Immutable connection settings. Construct on the main actor (for install-local identity storage).
public struct ShipNextConfiguration: Sendable {
  /// Default hosted ShipNext API server root.
  public static let defaultBaseURL = URL(string: "https://api.shipnext.tech")!

  public let projectKey: String
  /// Server root, e.g. https://api.shipnext.tech (without /v1).
  public let baseURL: URL
  public let bundleID: String
  public let voterID: String

  @MainActor
  public init(
    projectKey: String,
    baseURL: URL = Self.defaultBaseURL,
    externalUserID: String? = nil
  ) throws {
    guard let bundleID = Bundle.main.bundleIdentifier else {
      throw ShipNextError.configuration("The host app must have a Bundle Identifier.")
    }
    try self.init(
      projectKey: projectKey, baseURL: baseURL, bundleID: bundleID,
      voterID: VoterIdentity.resolve(externalUserID: externalUserID))
  }

  // Not public: the SDK always sends the real host Bundle ID. Tests use a controlled identity.
  init(
    projectKey: String,
    baseURL: URL = Self.defaultBaseURL,
    bundleID: String,
    voterID: String
  ) throws {
    try Self.validateHeader(projectKey, name: "projectKey", maximum: 100)
    try Self.validateHeader(bundleID, name: "Bundle ID", maximum: 255)
    try Self.validateHeader(voterID, name: "voterID", maximum: 128)
    guard let parts = URLComponents(url: baseURL, resolvingAgainstBaseURL: false),
      ["http", "https"].contains(parts.scheme?.lowercased() ?? ""),
      let host = parts.host, !host.isEmpty,
      parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil
    else {
      throw ShipNextError.configuration(
        "baseURL must be an HTTP(S) server root without credentials, query or fragment.")
    }
    self.projectKey = projectKey
    self.baseURL = baseURL
    self.bundleID = bundleID
    self.voterID = voterID
  }

  static func validateHeader(_ value: String, name: String, maximum: Int) throws {
    guard !value.isEmpty, value.utf8.count <= maximum,
      value.utf8.allSatisfy({ $0 >= 33 && $0 <= 126 })
    else {
      throw ShipNextError.configuration(
        "\(name) must contain 1–\(maximum) visible ASCII characters (no spaces or control characters)."
      )
    }
  }
}
