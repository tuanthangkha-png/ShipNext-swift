import Foundation
import Observation

@MainActor @Observable
final class BoardStore {
  private let service: any FeedbackService
  private var records: [UUID: FeatureRequest] = [:]
  private var allIDs: [UUID] = []
  private var generation = UUID()
  private var voteRevision: [UUID: Int] = [:]
  private var visibleLimit = 20
  private(set) var selectedCategory: FeedbackCategory?
  private(set) var selectedStatus: RequestStatus?
  private(set) var hasLoaded = false
  private(set) var isLoading = false
  private var voteWorkers: [UUID: UUID] = [:]
  var pendingVotes: Set<UUID> { Set(voteWorkers.keys) }
  private(set) var loadError: String?
  var voteError: String?

  init(service: any FeedbackService) { self.service = service }

  private var allItems: [FeatureRequest] { allIDs.compactMap { records[$0] } }
  private var categoryItems: [FeatureRequest] {
    guard let selectedCategory else { return allItems }
    return allItems.filter { $0.category == selectedCategory }
  }
  private var filteredItems: [FeatureRequest] {
    categoryItems.filter { selectedStatus == nil || $0.status == selectedStatus }
  }
  var items: [FeatureRequest] { Array(filteredItems.prefix(visibleLimit)) }
  var total: Int { filteredItems.count }
  var allCount: Int? { hasLoaded ? categoryItems.count : nil }
  var statusCounts: [RequestStatus: Int] {
    guard hasLoaded else { return [:] }
    let items = categoryItems
    return Dictionary(
      uniqueKeysWithValues: RequestStatus.allCases.map { status in
        (status, items.count { $0.status == status })
      })
  }
  var canLoadMore: Bool { visibleLimit < total }
  var showsSkeleton: Bool {
    allIDs.isEmpty && (isLoading || (!hasLoaded && loadError == nil))
  }
  func request(_ id: UUID) -> FeatureRequest? { records[id] }

  func selectCategory(_ category: FeedbackCategory?) {
    guard category != selectedCategory else { return }
    selectedCategory = category
    visibleLimit = 20
  }

  func selectStatus(_ status: RequestStatus?) {
    guard status != selectedStatus else { return }
    selectedStatus = status
    visibleLimit = 20
  }

  // Load only All. Commit a complete snapshot so local filters/counts never use partial pages.
  func refresh() async {
    let token = UUID()
    generation = token
    isLoading = true
    loadError = nil
    let revisions = voteRevision
    defer { if generation == token { isLoading = false } }
    do {
      var offset = 0
      var snapshot: [FeatureRequest] = []
      while true {
        try Task.checkCancellation()
        let page = try await service.requests(status: nil, limit: 100, offset: offset)
        guard generation == token else { return }
        try Task.checkCancellation()
        snapshot += page.items
        let next = offset + page.items.count
        if page.items.isEmpty || next >= page.total { break }
        guard next <= 100000 else {
          throw ShipNextError.validation(
            String(
              localized: "This board exceeds the server’s pagination limit.", bundle: .module))
        }
        offset = next
      }
      merge(snapshot, revisions: revisions)
      var seen: Set<UUID> = []
      allIDs = snapshot.map(\.id).filter { seen.insert($0).inserted }
      records = records.filter { seen.contains($0.key) }
      // Invalidate old vote workers even if a later snapshot brings the same ID back.
      voteWorkers = voteWorkers.filter { seen.contains($0.key) }
      voteRevision = voteRevision.filter { seen.contains($0.key) }
      hasLoaded = true
    } catch {
      if generation == token, !Self.isCancellation(error) { loadError = error.localizedDescription }
    }
  }

  func loadMore() { visibleLimit += 20 }
  func retryLoad() async { await refresh() }

  func toggleVote(_ id: UUID) async {
    guard let original = records[id] else { return }
    voteRevision[id, default: 0] += 1
    voteError = nil
    records[id] = original.settingVote(!original.hasVoted)
    // The existing worker will pick up the latest choice after its current request.
    guard voteWorkers[id] == nil else { return }
    let worker = UUID()
    voteWorkers[id] = worker
    var confirmed = original
    defer {
      if voteWorkers[id] == worker {
        voteRevision[id, default: 0] += 1
        voteWorkers.removeValue(forKey: id)
      }
    }
    while let desired = records[id] {
      let revision = voteRevision[id, default: 0]
      do {
        let response = try await service.setVote(requestID: id, voted: desired.hasVoted)
        guard voteWorkers[id] == worker, let latest = records[id]?.hasVoted else { return }
        confirmed = try response.confirmingVote(for: id, voted: desired.hasVoted)
        records[id] = confirmed.settingVote(latest)
        if latest == confirmed.hasVoted { return }
      } catch {
        guard voteWorkers[id] == worker else { return }
        // A failed older request must not undo a newer tap. The endpoint sets an
        // explicit boolean, so sending the latest choice also resolves uncertain saves.
        if !Self.isCancellation(error), voteRevision[id, default: 0] != revision {
          continue
        }
        records[id] = confirmed
        if !Self.isCancellation(error) { voteError = error.localizedDescription }
        return
      }
    }
  }

  func didSubmit(_ item: FeatureRequest) {
    records[item.id] = item
    if !allIDs.contains(item.id) { allIDs.append(item.id) }
    hasLoaded = true
    generation = UUID()
    isLoading = false
  }

  private func merge(_ items: [FeatureRequest], revisions: [UUID: Int]) {
    for item in items
    where records[item.id] == nil
      || (voteWorkers[item.id] == nil
        && revisions[item.id, default: 0] == voteRevision[item.id, default: 0])
    {
      records[item.id] = item
    }
  }

  private static func isCancellation(_ error: any Error) -> Bool {
    error is CancellationError || (error as? URLError)?.code == .cancelled
  }
}
