import Foundation
import Testing

@testable import ShipNextKit

let sampleID = UUID(uuidString: "11111111-1111-4111-8111-111111111111")!
let sampleJSON =
  #"{"id":"11111111-1111-4111-8111-111111111111","title":"Widgets","description":"Home Screen widgets","status":"in_progress","votes_count":24,"hasVoted":true,"created_at":"2026-12-06T03:00:00.123456Z"}"#

actor StubTransport: HTTPTransport {
  enum Reply: Sendable {
    case http(Int, String, [String: String] = [:])
    case network(URLError.Code)
  }
  var replies: [Reply]
  var requests: [URLRequest] = []
  init(_ replies: [Reply]) { self.replies = replies }
  func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
    requests.append(request)
    guard !replies.isEmpty else { throw URLError(.badServerResponse) }
    switch replies.removeFirst() {
    case .http(let code, let body, let headers):
      return (
        Data(body.utf8),
        HTTPURLResponse(
          url: request.url!, statusCode: code, httpVersion: nil, headerFields: headers)!
      )
    case .network(let code): throw URLError(code)
    }
  }
}

func configuration() throws -> ShipNextConfiguration {
  try ShipNextConfiguration(
    projectKey: "sn_demo_local_only", baseURL: URL(string: "http://127.0.0.1:8000")!,
    bundleID: "com.shipnext.demo", voterID: "person-1")
}

@Suite struct ClientTests {
  @Test func listUsesContractHeadersQueryAndMixedJSONKeys() async throws {
    let transport = StubTransport([
      .http(200, "{\"items\":[\(sampleJSON)],\"total\":27,\"limit\":20,\"offset\":0}")
    ])
    let client = ShipNextClient(
      configuration: try configuration(), transport: transport, retryDelay: .zero)
    let page = try await client.requests(status: .inProgress)
    #expect(page.total == 27)
    #expect(page.items.first?.votesCount == 24)
    #expect(page.items.first?.hasVoted == true)
    #expect(page.items.first?.status == .inProgress)
    #expect(page.items.first?.category == .feature)
    #expect(page.items.first?.createdAt.timeIntervalSince1970 == 1796526000.123456)
    let request = try #require(await transport.requests.first)
    #expect(request.httpMethod == "GET")
    #expect(request.url?.path == "/v1/requests")
    let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems
    #expect(query?.contains(URLQueryItem(name: "status", value: "in_progress")) == true)
    #expect(query?.contains(URLQueryItem(name: "limit", value: "20")) == true)
    #expect(query?.contains(URLQueryItem(name: "offset", value: "0")) == true)
    #expect(request.value(forHTTPHeaderField: "X-Project-Key") == "sn_demo_local_only")
    #expect(request.value(forHTTPHeaderField: "X-Bundle-ID") == "com.shipnext.demo")
    #expect(request.value(forHTTPHeaderField: "X-Voter-ID") == "person-1")
    #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
  }

  @Test func createRetriesWithSameKeyAndTrimmedPayload() async throws {
    let transport = StubTransport([.network(.timedOut), .http(201, sampleJSON)])
    let client = ShipNextClient(
      configuration: try configuration(), transport: transport, retryDelay: .zero)
    let key = UUID()
    _ = try await client.submit(
      FeedbackDraft(title: " Widgets \n", description: " Home Screen widgets "), idempotencyKey: key
    )
    let requests = await transport.requests
    #expect(requests.count == 2)
    for request in requests {
      #expect(request.httpMethod == "POST")
      #expect(request.value(forHTTPHeaderField: "Idempotency-Key") == key.uuidString)
      let body =
        try JSONSerialization.jsonObject(with: #require(request.httpBody)) as? [String: String]
      #expect(body == ["title": "Widgets", "description": "Home Screen widgets", "category": "feature"])
    }
  }

  @Test func sendsAndFiltersByCategory() async throws {
    let bug = sampleJSON.replacingOccurrences(of: "{", with: #"{"category":"bug","#)
    let transport = StubTransport([
      .http(201, bug),
      .http(200, "{\"items\":[\(bug)],\"total\":1,\"limit\":20,\"offset\":0}"),
    ])
    let client = ShipNextClient(
      configuration: try configuration(), transport: transport, retryDelay: .zero)
    let created = try await client.submit(
      FeedbackDraft(title: "Widgets", description: "Home Screen widgets", category: .bug))
    #expect(created.category == .bug)
    #expect(created.settingVote(false).category == .bug)
    let page = try await client.requests(status: .inProgress, category: .bug)
    #expect(page.items == [created])
    let calls = await transport.requests
    let body = try JSONSerialization.jsonObject(with: #require(calls[0].httpBody)) as? [String: String]
    #expect(body?["category"] == "bug")
    #expect(calls[1].url?.query?.contains("category=bug") == true)
  }

  @Test(arguments: [true, false])
  func voteRejectsMismatchedConfirmationWithoutRetry(wrongID: Bool) async throws {
    let transport = StubTransport([.http(200, sampleJSON)])
    let client = ShipNextClient(
      configuration: try configuration(), transport: transport, retryDelay: .zero)
    let (id, voted) = wrongID ? (UUID(), true) : (sampleID, false)
    await #expect(throws: ShipNextError.invalidResponse) {
      try await client.setVote(requestID: id, voted: voted)
    }
    #expect(await transport.requests.count == 1)
  }

  @Test func voteSetsBooleanAndCanBeRepeatedSafely() async throws {
    let unvoted = sampleJSON.replacingOccurrences(of: "true", with: "false")
    let transport = StubTransport([.http(503, "unavailable"), .http(200, unvoted)])
    let client = ShipNextClient(
      configuration: try configuration(), transport: transport, retryDelay: .zero)
    let result = try await client.setVote(requestID: sampleID, voted: false)
    #expect(!result.hasVoted)
    let requests = await transport.requests
    #expect(requests.count == 2)
    for request in requests {
      #expect(request.url?.path == "/v1/requests/11111111-1111-4111-8111-111111111111/vote")
      #expect(String(data: request.httpBody!, encoding: .utf8) == #"{"voted":false}"#)
    }
  }

  @Test func quotaAndRetryAfterAreStructuredAndNeverRetried() async throws {
    for (status, code, retry) in [
      (403, "free_feedback_limit_reached", nil as Int?), (429, "rate_limit_exceeded", 17),
      (401, "invalid_project_key", nil), (403, "bundle_id_mismatch", nil),
      (409, "idempotency_key_conflict", nil), (422, "validation_error", nil),
    ] {
      let transport = StubTransport([
        .http(status, "{\"error\":{\"code\":\"\(code)\"}}", ["Retry-After": "17"])
      ])
      let client = ShipNextClient(
        configuration: try configuration(), transport: transport, retryDelay: .zero)
      do {
        _ = try await client.requests()
        Issue.record("Expected HTTP error")
      } catch let error as ShipNextError {
        #expect(error == .api(statusCode: status, code: code, retryAfter: retry))
      }
      #expect(await transport.requests.count == 1)
    }
  }

  @Test func retriesAreBoundedAndMalformedResponsesFailClearly() async throws {
    let transport = StubTransport([.http(503, "down"), .http(503, "down"), .http(200, sampleJSON)])
    let client = ShipNextClient(
      configuration: try configuration(), transport: transport, retryDelay: .zero)
    await #expect(throws: ShipNextError.self) { try await client.requests() }
    #expect(await transport.requests.count == 2)
    let invalid = ShipNextClient(
      configuration: try configuration(), transport: StubTransport([.http(200, "{}")]),
      retryDelay: .zero)
    await #expect(throws: ShipNextError.invalidResponse) { try await invalid.requests() }
  }

  @Test func cancellationDoesNotRetry() async throws {
    let transport = StubTransport([.network(.cancelled), .http(200, sampleJSON)])
    let client = ShipNextClient(
      configuration: try configuration(), transport: transport, retryDelay: .zero)
    await #expect(throws: CancellationError.self) { try await client.requests() }
    #expect(await transport.requests.count == 1)
  }

  @Test func cancellationDuringRetryBackoffStopsSecondAttempt() async throws {
    let transport = StubTransport([.network(.timedOut), .http(200, sampleJSON)])
    let client = ShipNextClient(
      configuration: try configuration(), transport: transport, retryDelay: .seconds(10))
    let task = Task { try await client.requests() }
    while await transport.requests.isEmpty { await Task.yield() }
    task.cancel()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(await transport.requests.count == 1)
  }

  @Test func baseURLPrefixIsPreservedAndOfflineErrorsAreNotRetried() async throws {
    let config = try ShipNextConfiguration(
      projectKey: "key", baseURL: URL(string: "https://example.com/feedback/")!,
      bundleID: "com.demo.app", voterID: "voter")
    let transport = StubTransport([.network(.notConnectedToInternet)])
    let client = ShipNextClient(configuration: config, transport: transport, retryDelay: .zero)
    await #expect(throws: ShipNextError.network(.notConnectedToInternet)) {
      try await client.requests()
    }
    #expect(await transport.requests.count == 1)
    #expect(await transport.requests.first?.url?.path == "/feedback/v1/requests")
  }

  @Test func validatesPagingBeforeSending() async throws {
    let transport = StubTransport([])
    let client = ShipNextClient(
      configuration: try configuration(), transport: transport, retryDelay: .zero)
    for limit in [0, 101] {
      await #expect(throws: ShipNextError.self) { try await client.requests(limit: limit) }
    }
    await #expect(throws: ShipNextError.self) { try await client.requests(offset: 100001) }
    #expect(await transport.requests.isEmpty)
  }

  @Test func parsesNonFractionalAndOffsetDates() throws {
    for date in ["2026-12-06T03:00:00Z", "2026-12-06T10:00:00+07:00"] {
      let json = sampleJSON.replacingOccurrences(of: "2026-12-06T03:00:00.123456Z", with: date)
      let item = try ShipNextClient.decoder().decode(FeatureRequest.self, from: Data(json.utf8))
      #expect(item.createdAt.timeIntervalSince1970 == 1_796_526_000)
    }
  }
}

@Suite @MainActor struct ConfigurationTests {
  @Test func anonymousIdentityPersistsAndExternalIdentityDoesNotReplaceIt() throws {
    let name = "ShipNextTests.\(UUID())"
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    let first = try VoterIdentity.resolve(externalUserID: nil, defaults: defaults)
    #expect(UUID(uuidString: first) != nil)
    #expect(try VoterIdentity.resolve(externalUserID: nil, defaults: defaults) == first)
    #expect(
      try VoterIdentity.resolve(externalUserID: "account-123", defaults: defaults) == "account-123")
    #expect(try VoterIdentity.resolve(externalUserID: nil, defaults: defaults) == first)
    for invalid in ["", " \n", "x\r\ny", String(repeating: "x", count: 129), "user😀"] {
      #expect(throws: ShipNextError.self) {
        try VoterIdentity.resolve(externalUserID: invalid, defaults: defaults)
      }
    }
  }

  @Test func configurationRejectsInvalidURLsAndHeaders() throws {
    for url in [
      "ftp://example.com", "https://example.com?secret=x", "https://user:password@example.com",
      "https://example.com/#fragment",
    ] {
      #expect(throws: ShipNextError.self) {
        try ShipNextConfiguration(
          projectKey: "key", baseURL: URL(string: url)!, bundleID: "com.demo.app", voterID: "voter")
      }
    }
    #expect(throws: ShipNextError.self) {
      try ShipNextConfiguration(
        projectKey: "bad\nkey", baseURL: URL(string: "https://example.com")!,
        bundleID: "com.demo.app", voterID: "voter")
    }
  }

  @Test func defaultBaseURLUsesProductionAPI() throws {
    #expect(ShipNextConfiguration.defaultBaseURL.absoluteString == "https://api.shipnext.tech")
    let config = try ShipNextConfiguration(
      projectKey: "sn_live_test", bundleID: "com.demo.app", voterID: "voter")
    #expect(config.baseURL == ShipNextConfiguration.defaultBaseURL)
  }

  @Test func rateLimitErrorUsesSingularAndPlural() {
    let oneSecond = ShipNextError.api(
      statusCode: 429, code: "rate_limit_exceeded", retryAfter: 1
    ).errorDescription
    let manySeconds = ShipNextError.api(
      statusCode: 429, code: "rate_limit_exceeded", retryAfter: 17
    ).errorDescription
    let unknown = ShipNextError.api(
      statusCode: 429, code: "rate_limit_exceeded", retryAfter: nil
    ).errorDescription
    #expect(oneSecond == "Too many requests. Try again in 1 second.")
    #expect(manySeconds == "Too many requests. Try again in 17 seconds.")
    #expect(unknown == "Too many requests. Please wait a moment and try again.")
  }

  @Test func draftValidationMatchesPythonUnicodeScalarLimits() throws {
    #expect(throws: ShipNextError.self) { try FeedbackDraft(title: " \n", description: "text") }
    #expect(throws: ShipNextError.self) { try FeedbackDraft(title: "title", description: "a\0b") }
    #expect(throws: ShipNextError.self) {
      try FeedbackDraft(title: String(repeating: "😀", count: 121), description: "text")
    }
    #expect(throws: ShipNextError.self) {
      try FeedbackDraft(title: "title", description: String(repeating: "x", count: 5001))
    }
    let draft = try FeedbackDraft(
      title: String(repeating: "😀", count: 120), description: String(repeating: "x", count: 5000))
    #expect(draft.title.unicodeScalars.count == 120)
  }
}
