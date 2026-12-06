import Foundation

@MainActor
enum VoterIdentity {
  private static let storageKey = "com.shipnext.anonymous-voter-id"

  static func resolve(externalUserID: String?, defaults: UserDefaults = .standard) throws -> String
  {
    if let externalUserID {
      try ShipNextConfiguration.validateHeader(externalUserID, name: "externalUserID", maximum: 128)
      return externalUserID
    }
    if let stored = defaults.string(forKey: storageKey), UUID(uuidString: stored) != nil {
      return stored
    }
    let value = UUID().uuidString
    defaults.set(value, forKey: storageKey)
    return value
  }
}
