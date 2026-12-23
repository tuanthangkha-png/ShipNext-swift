import Foundation
import Testing

@testable import ShipNextKit

@Test func allSupportedLocalizationsMatchEnglishKeysAndPlaceholders() throws {
  let supported = ["en", "vi", "fr", "de", "it", "es", "ja", "ko", "zh-Hans", "pt-BR"]
  let bundle = Bundle.module

  func loadTable(_ language: String) throws -> [String: String] {
    let url = try #require(
      bundle.url(forResource: "Localizable", withExtension: "strings", subdirectory: "\(language).lproj")
        ?? Bundle(path: bundle.path(forResource: language, ofType: "lproj") ?? "")?
          .url(forResource: "Localizable", withExtension: "strings"),
      "Missing Localizable.strings for \(language)"
    )
    let raw = try #require(NSDictionary(contentsOf: url) as? [String: String])
    return raw
  }

  let english = try loadTable("en")
  #expect(!english.isEmpty)

  let requiredKeys = [
    "This board exceeds the server’s pagination limit.",
    "1 vote",
    "%lld votes",
    "Too many requests. Try again in 1 second.",
    "Too many requests. Try again in %lld seconds.",
    "Request unavailable",
    "Discard draft?",
    "Discard",
    "Keep Editing",
    "Feature",
    "Bug",
    "Other",
  ]
  for key in requiredKeys {
    #expect(english[key] != nil, "Missing required key \(key) in en")
  }

  let englishKeys = Set(english.keys)
  for language in supported where language != "en" {
    let table = try loadTable(language)
    #expect(Set(table.keys) == englishKeys, "Key mismatch for \(language)")
    for (key, enValue) in english {
      let localized = try #require(table[key], "Missing key \(key) in \(language)")
      #expect(!localized.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "Empty value for \(key) in \(language)")
      let enPlaceholders = enValue.components(separatedBy: "%lld").count - 1
      let locPlaceholders = localized.components(separatedBy: "%lld").count - 1
      #expect(locPlaceholders == enPlaceholders, "Placeholder mismatch for \(key) in \(language)")
    }
  }
}
