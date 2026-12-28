import Foundation

/// Thread-safe HTTP API. Creating feedback and setting a vote are safe to retry.
public actor ShipNextClient: FeedbackService {
  public let configuration: ShipNextConfiguration
  private let transport: any HTTPTransport
  private let retryDelay: Duration

  public init(configuration: ShipNextConfiguration, session: URLSession = .shared) {
    self.configuration = configuration
    self.transport = URLSessionTransport(session: session)
    self.retryDelay = .milliseconds(350)
  }

  init(configuration: ShipNextConfiguration, transport: any HTTPTransport, retryDelay: Duration) {
    self.configuration = configuration
    self.transport = transport
    self.retryDelay = retryDelay
  }

  public func requests(status: RequestStatus? = nil, limit: Int = 20, offset: Int = 0) async throws
    -> FeedbackPage
  {
    try await requests(status: status, category: nil, limit: limit, offset: offset)
  }

  public func requests(
    status: RequestStatus? = nil, category: FeedbackCategory?, limit: Int = 20, offset: Int = 0
  ) async throws -> FeedbackPage {
    guard (1...100).contains(limit), (0...100000).contains(offset) else {
      throw ShipNextError.validation("Pagination requires limit 1–100 and offset 0–100000.")
    }
    var query = [
      URLQueryItem(name: "limit", value: String(limit)),
      URLQueryItem(name: "offset", value: String(offset)),
    ]
    if let status { query.append(URLQueryItem(name: "status", value: status.rawValue)) }
    if let category { query.append(URLQueryItem(name: "category", value: category.rawValue)) }
    var parts = URLComponents(
      url: configuration.baseURL.appending(path: "v1/requests"), resolvingAgainstBaseURL: false)
    parts?.queryItems = query
    guard let url = parts?.url else { throw ShipNextError.configuration("Invalid baseURL.") }
    return try await perform(request(url: url, method: "GET"))
  }

  /// Keep this UUID for a manual retry of the same draft, even after a timeout.
  public func submit(_ draft: FeedbackDraft, idempotencyKey: UUID = UUID()) async throws
    -> FeatureRequest
  {
    var request = request(url: configuration.baseURL.appending(path: "v1/requests"), method: "POST")
    request.httpBody = try JSONEncoder().encode(draft)
    request.setValue(idempotencyKey.uuidString, forHTTPHeaderField: "Idempotency-Key")
    return try await perform(request)
  }

  /// Sets a desired state; it never toggles blindly on the server.
  public func setVote(requestID: UUID, voted: Bool) async throws -> FeatureRequest {
    var request = request(
      url: configuration.baseURL.appending(path: "v1/requests/\(requestID.uuidString)/vote"),
      method: "POST")
    request.httpBody = Data("{\"voted\":\(voted)}".utf8)
    let response: FeatureRequest = try await perform(request)
    return try response.confirmingVote(for: requestID, voted: voted)
  }

  private func request(url: URL, method: String) -> URLRequest {
    var request = URLRequest(
      url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
    request.httpMethod = method
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    if method == "POST" { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
    request.setValue(configuration.projectKey, forHTTPHeaderField: "X-Project-Key")
    request.setValue(configuration.bundleID, forHTTPHeaderField: "X-Bundle-ID")
    request.setValue(configuration.voterID, forHTTPHeaderField: "X-Voter-ID")
    return request
  }

  private func perform<T: Decodable & Sendable>(_ request: URLRequest) async throws -> T {
    for attempt in 0...1 {
      try Task.checkCancellation()
      do {
        let (data, response) = try await transport.send(request)
        try Task.checkCancellation()
        if [500, 502, 503, 504].contains(response.statusCode), attempt == 0 {
          try await Task.sleep(for: retryDelay)
          continue
        }
        guard (200..<300).contains(response.statusCode) else {
          let envelope = try? JSONDecoder().decode(ErrorEnvelope.self, from: data)
          let retryAfter =
            response.statusCode == 429
            ? response.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init).map { max(0, $0) }
            : nil
          throw ShipNextError.api(
            statusCode: response.statusCode,
            code: envelope?.error.code ?? "http_\(response.statusCode)", retryAfter: retryAfter)
        }
        do { return try Self.decoder().decode(T.self, from: data) } catch {
          throw ShipNextError.invalidResponse
        }
      } catch let error as URLError {
        if error.code == .cancelled || Task.isCancelled { throw CancellationError() }
        if attempt == 0,
          [.timedOut, .networkConnectionLost, .cannotConnectToHost, .dnsLookupFailed].contains(
            error.code)
        {
          try await Task.sleep(for: retryDelay)
          continue
        }
        throw ShipNextError.network(error.code)
      }
    }
    throw ShipNextError.invalidResponse
  }

  static func decoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .custom { decoder in
      let container = try decoder.singleValueContainer()
      let text = try container.decode(String.self)
      let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
      if let date = try? fractional.parse(text) { return date }
      if let date = try? Date.ISO8601FormatStyle().parse(text) { return date }
      throw DecodingError.dataCorruptedError(
        in: container, debugDescription: "Invalid ISO-8601 date")
    }
    return decoder
  }
}

private struct ErrorEnvelope: Decodable {
  let error: Body
  struct Body: Decodable { let code: String }
}
