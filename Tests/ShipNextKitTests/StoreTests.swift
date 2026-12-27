import Foundation
#if canImport(SwiftUI)
  import SwiftUI
#endif
import Testing

@testable import ShipNextKit

func item(
  id: UUID = sampleID, votes: Int = 24, voted: Bool = false, status: RequestStatus = .inProgress,
  category: FeedbackCategory = .feature
) -> FeatureRequest {
  FeatureRequest(
    id: id, title: "Widgets", description: "Home Screen widgets", status: status, votesCount: votes,
    hasVoted: voted, createdAt: Date(timeIntervalSince1970: 1_796_526_000), category: category)
}
func page(_ items: [FeatureRequest], total: Int? = nil, offset: Int = 0) -> FeedbackPage {
  FeedbackPage(items: items, total: total ?? items.count, limit: 20, offset: offset)
}

actor ControlledService: FeedbackService {
  struct ListCall: Sendable {
    let status: RequestStatus?
    let limit: Int
    let offset: Int
  }
  private var listWaiters: [CheckedContinuation<FeedbackPage, Error>?] = []
  private var voteWaiters: [CheckedContinuation<FeatureRequest, Error>?] = []
  var lists: [ListCall] = []
  var votes: [(UUID, Bool)] = []
  var submissions: [(FeedbackDraft, UUID)] = []
  var submitReplies: [Result<FeatureRequest, ShipNextError>] = []

  func requests(status: RequestStatus?, limit: Int, offset: Int) async throws -> FeedbackPage {
    lists.append(ListCall(status: status, limit: limit, offset: offset))
    return try await withCheckedThrowingContinuation { listWaiters.append($0) }
  }
  func setVote(requestID: UUID, voted: Bool) async throws -> FeatureRequest {
    votes.append((requestID, voted))
    return try await withCheckedThrowingContinuation { voteWaiters.append($0) }
  }
  func submit(_ draft: FeedbackDraft, idempotencyKey: UUID) async throws -> FeatureRequest {
    submissions.append((draft, idempotencyKey))
    return try submitReplies.removeFirst().get()
  }
  func setSubmitReplies(_ replies: [Result<FeatureRequest, ShipNextError>]) {
    submitReplies = replies
  }
  func finishList(_ index: Int, _ result: Result<FeedbackPage, ShipNextError>) {
    listWaiters[index]?.resume(with: result.mapError { $0 as any Error })
    listWaiters[index] = nil
  }
  func finishVote(_ index: Int, _ result: Result<FeatureRequest, ShipNextError>) {
    voteWaiters[index]?.resume(with: result.mapError { $0 as any Error })
    voteWaiters[index] = nil
  }
  func waitForLists(_ count: Int) async {
    while listWaiters.count < count { await Task.yield() }
  }
  func waitForVotes(_ count: Int) async {
    while voteWaiters.count < count { await Task.yield() }
  }
}

@Suite @MainActor struct StoreTests {
  func loaded() async -> (BoardStore, ControlledService) {
    let service = ControlledService()
    let store = BoardStore(service: service)
    let load = Task { await store.refresh() }
    await service.waitForLists(1)
    await service.finishList(0, .success(page([item()])))
    await load.value
    return (store, service)
  }

  @Test func categoryAndStatusFiltersComposeWithoutExtraRequests() async {
    let (store, service) = await loaded()
    store.didSubmit(item(id: UUID(), status: .planned, category: .bug))
    store.didSubmit(item(id: UUID(), status: .done, category: .other))
    store.selectCategory(.bug)
    #expect(store.allCount == 1)
    #expect(store.statusCounts[.planned] == 1)
    #expect(store.statusCounts[.inProgress] == 0)
    store.selectStatus(.done)
    #expect(store.items.isEmpty)
    store.selectCategory(.other)
    #expect(store.items.map(\.category) == [.other])
    store.selectCategory(nil)
    #expect(store.allCount == 3)
    #expect(store.total == 1)
    #expect(await service.lists.count == 1)
  }

  @Test func voteIsOptimisticAndCoalescesRapidTaps() async {
    let (store, service) = await loaded()
    let vote = Task { await store.toggleVote(sampleID) }
    await service.waitForVotes(1)
    #expect(store.request(sampleID)?.hasVoted == true)
    #expect(store.items.first?.votesCount == 25)
    #expect(store.pendingVotes.contains(sampleID))
    await store.toggleVote(sampleID)
    #expect(store.request(sampleID)?.hasVoted == false)
    #expect(store.items.first?.votesCount == 24)
    await store.toggleVote(sampleID)
    #expect(store.request(sampleID)?.hasVoted == true)
    #expect(store.items.first?.votesCount == 25)
    #expect(await service.votes.count == 1)
    await service.finishVote(0, .success(item(votes: 29, voted: true)))
    await vote.value
    #expect(await service.votes.count == 1)
    #expect(store.request(sampleID)?.votesCount == 29)
    #expect(!store.pendingVotes.contains(sampleID))
  }

  @Test func latestChoiceSavesAfterInFlightVoteWithoutFlicker() async {
    let (store, service) = await loaded()
    let vote = Task { await store.toggleVote(sampleID) }
    await service.waitForVotes(1)
    await store.toggleVote(sampleID)
    await service.finishVote(0, .success(item(votes: 29, voted: true)))
    await service.waitForVotes(2)
    #expect(store.request(sampleID)?.hasVoted == false)
    #expect(store.request(sampleID)?.votesCount == 28)
    #expect(await service.votes.map { $0.1 } == [true, false])
    await service.finishVote(1, .success(item(votes: 28, voted: false)))
    await vote.value
    #expect(!store.pendingVotes.contains(sampleID))
    #expect(store.voteError == nil)
  }

  @Test func olderFailureDoesNotRollBackNewerChoice() async {
    let (store, service) = await loaded()
    let vote = Task { await store.toggleVote(sampleID) }
    await service.waitForVotes(1)
    await store.toggleVote(sampleID)
    await service.finishVote(0, .failure(.network(.notConnectedToInternet)))
    await service.waitForVotes(2)
    #expect(store.request(sampleID)?.hasVoted == false)
    #expect(store.voteError == nil)
    await service.finishVote(1, .success(item()))
    await vote.value
    #expect(await service.votes.map { $0.1 } == [true, false])
    #expect(store.request(sampleID)?.votesCount == 24)
  }

  @Test(arguments: [true, false])
  func invalidVoteConfirmationDoesNotReplaceCardOrResubmit(wrongID: Bool) async {
    let (store, service) = await loaded()
    let reply = wrongID ? item(id: UUID(), voted: true) : item(voted: false)
    let vote = Task { await store.toggleVote(sampleID) }
    await service.waitForVotes(1)
    await service.finishVote(0, .success(reply))
    await vote.value

    #expect(await service.votes.count == 1)
    #expect(store.items == [item()])
    #expect(store.voteError == ShipNextError.invalidResponse.localizedDescription)
    #expect(store.pendingVotes.isEmpty)
  }

  @Test func voteFailureRollsBackAndShowsError() async {
    let (store, service) = await loaded()
    let vote = Task { await store.toggleVote(sampleID) }
    await service.waitForVotes(1)
    await service.finishVote(0, .failure(.network(.notConnectedToInternet)))
    await vote.value
    #expect(store.items.first?.votesCount == 24)
    #expect(store.items.first?.hasVoted == false)
    #expect(store.voteError != nil)
    #expect(!store.pendingVotes.contains(sampleID))
  }

  @Test func staleRefreshCannotUndoConfirmedVote() async {
    let (store, service) = await loaded()
    let refresh = Task { await store.refresh() }
    await service.waitForLists(2)
    let vote = Task { await store.toggleVote(sampleID) }
    await service.waitForVotes(1)
    await service.finishVote(0, .success(item(votes: 25, voted: true)))
    await vote.value
    await service.finishList(1, .success(page([item(votes: 24, voted: false)])))
    await refresh.value
    #expect(store.items.first?.hasVoted == true)
    #expect(store.items.first?.votesCount == 25)
  }

  @Test func filtersAndCountsUseOnlyAllCache() async {
    let service = ControlledService()
    let store = BoardStore(service: service)
    let load = Task { await store.refresh() }
    await service.waitForLists(1)
    let doneID = UUID()
    await service.finishList(0, .success(page([item(), item(id: doneID, status: .done)])))
    await load.value
    store.selectStatus(.done)
    #expect(store.items.map(\.id) == [doneID])
    #expect(store.total == 1)
    #expect(store.allCount == 2)
    #expect(store.statusCounts[.pending] == 0)
    #expect(store.statusCounts[.done] == 1)
    store.selectStatus(.pending)
    #expect(store.items.isEmpty)
    store.selectStatus(nil)
    #expect(store.items.count == 2)
    #expect(await service.lists.count == 1)
    #expect(await service.lists[0].status == nil)
  }

  @Test func refreshFetchesAllPagesThenPaginatesLocally() async {
    let service = ControlledService()
    let store = BoardStore(service: service)
    let load = Task { await store.refresh() }
    await service.waitForLists(1)
    #expect(store.showsSkeleton)
    let first = (0..<20).map { _ in item(id: UUID(), status: .planned) }
    await service.finishList(0, .success(page(first, total: 22)))
    await service.waitForLists(2)
    #expect(await service.lists[1].offset == 20)
    #expect(await service.lists[1].status == nil)
    #expect(store.showsSkeleton)
    await service.finishList(
      1, .success(page([first[0], item(id: UUID(), status: .done)], total: 22, offset: 20)))
    await load.value
    #expect(!store.showsSkeleton)
    #expect(store.allCount == 21)
    #expect(store.items.count == 20)
    #expect(store.canLoadMore)
    store.loadMore()
    #expect(store.items.count == 21)
    #expect(!store.canLoadMore)
    store.selectStatus(.done)
    #expect(store.items.count == 1)
    #expect(await service.lists.count == 2)
  }

  @Test func filterChangedDuringRefreshUsesLatestLocalSelection() async {
    let service = ControlledService()
    let store = BoardStore(service: service)
    let load = Task { await store.refresh() }
    await service.waitForLists(1)
    store.selectStatus(.done)
    #expect(store.showsSkeleton)
    await service.finishList(0, .success(page([item(), item(id: UUID(), status: .done)])))
    await load.value
    #expect(store.selectedStatus == .done)
    #expect(store.items.first?.status == .done)
    #expect(await service.lists.count == 1)
  }

  @Test func failedRefreshKeepsCompleteCacheAndRetryStartsAtZero() async {
    let (store, service) = await loaded()
    let refresh = Task { await store.refresh() }
    await service.waitForLists(2)
    #expect(!store.showsSkeleton)
    await service.finishList(1, .success(page([item(votes: 99)], total: 2)))
    await service.waitForLists(3)
    await service.finishList(2, .failure(.network(.timedOut)))
    await refresh.value
    #expect(store.items.first?.votesCount == 24)
    #expect(store.loadError != nil)
    let retry = Task { await store.retryLoad() }
    await service.waitForLists(4)
    #expect(await service.lists[3].offset == 0)
    await service.finishList(3, .success(page([item(votes: 40)])))
    await retry.value
    #expect(store.items.first?.votesCount == 40)
    #expect(store.loadError == nil)
  }

  @Test func olderRefreshCannotReplaceNewerSnapshot() async {
    let service = ControlledService()
    let store = BoardStore(service: service)
    let old = Task { await store.refresh() }
    await service.waitForLists(1)
    let new = Task { await store.refresh() }
    await service.waitForLists(2)
    await service.finishList(1, .success(page([item(votes: 50)])))
    await new.value
    await service.finishList(0, .success(page([item(votes: 1)])))
    await old.value
    #expect(store.items.first?.votesCount == 50)
    #expect(!store.isLoading)
  }

  @Test func emptyAndInitialFailureStopSkeleton() async {
    let service = ControlledService()
    let store = BoardStore(service: service)
    #expect(store.showsSkeleton)
    let load = Task { await store.refresh() }
    await service.waitForLists(1)
    await service.finishList(0, .failure(.network(.timedOut)))
    await load.value
    #expect(!store.showsSkeleton)
    #expect(store.loadError != nil)
    let retry = Task { await store.retryLoad() }
    await service.waitForLists(2)
    #expect(store.showsSkeleton)
    await service.finishList(1, .success(page([])))
    await retry.value
    #expect(!store.showsSkeleton)
    #expect(store.allCount == 0)
  }

  @Test(arguments: [true, false])
  func refreshRemovesDeletedRequestEvenWhenVoteIsInFlight(succeeds: Bool) async {
    let (store, service) = await loaded()
    let vote = Task { await store.toggleVote(sampleID) }
    await service.waitForVotes(1)
    let refresh = Task { await store.refresh() }
    await service.waitForLists(2)
    await service.finishList(1, .success(page([])))
    await refresh.value
    #expect(store.items.isEmpty)
    #expect(store.request(sampleID) == nil)

    await service.finishVote(
      0, succeeds ? .success(item(votes: 25, voted: true)) : .failure(.network(.timedOut)))
    await vote.value
    #expect(store.request(sampleID) == nil)
    #expect(!store.pendingVotes.contains(sampleID))
    #expect(await service.votes.count == 1)
  }

  @Test(arguments: [true, false])
  func oldVoteCannotReplaceRequestRestoredByALaterRefresh(succeeds: Bool) async {
    let (store, service) = await loaded()
    let oldVote = Task { await store.toggleVote(sampleID) }
    await service.waitForVotes(1)

    let removal = Task { await store.refresh() }
    await service.waitForLists(2)
    await service.finishList(1, .success(page([])))
    await removal.value
    #expect(store.pendingVotes.isEmpty)

    let restored = item(votes: 50, voted: true, status: .planned)
    let newSnapshot = Task { await store.refresh() }
    await service.waitForLists(3)
    await service.finishList(2, .success(page([restored])))
    await newSnapshot.value
    await service.finishVote(
      0, succeeds ? .success(item(votes: 25, voted: true)) : .failure(.network(.timedOut)))
    await oldVote.value

    #expect(store.items == [restored])
    #expect(store.voteError == nil)
    #expect(await service.votes.count == 1)
  }

  @Test func refreshPrunesDeletedRequestsFromRecords() async {
    let (store, service) = await loaded()
    #expect(store.request(sampleID) != nil)
    let refresh = Task { await store.refresh() }
    await service.waitForLists(2)
    let replacement = item(id: UUID(), status: .planned)
    await service.finishList(1, .success(page([replacement])))
    await refresh.value
    #expect(store.request(sampleID) == nil)
    #expect(store.request(replacement.id) == replacement)
  }

}

@Suite @MainActor struct ComposerTests {
  @Test func categoryDefaultsToFeatureAndChangesRetryIdentity() async {
    let service = ControlledService()
    await service.setSubmitReplies([.failure(.network(.timedOut)), .success(item(category: .bug))])
    let composer = ComposerStore(service: service)
    composer.title = "Widgets"
    composer.description = "Missing widgets"
    _ = await composer.submit()
    composer.category = .bug
    _ = await composer.submit()
    let sent = await service.submissions
    #expect(sent[0].0.category == .feature)
    #expect(sent[1].0.category == .bug)
    #expect(sent[0].1 != sent[1].1)
    #expect(ComposerStore(service: service).category == .feature)
  }

  @Test func unchangedDraftRetryKeepsKeyAndEditingGetsFreshKey() async throws {
    let service = ControlledService()
    await service.setSubmitReplies([
      .failure(.network(.timedOut)), .failure(.network(.timedOut)), .success(item()),
    ])
    let composer = ComposerStore(service: service)
    composer.title = "Widgets"
    composer.description = "Home Screen widgets"
    #expect(await composer.submit() == nil)
    #expect(composer.errorMessage != nil)
    #expect(await composer.submit() == nil)
    composer.description = "Lock Screen widgets"
    #expect(await composer.submit() != nil)
    let sent = await service.submissions
    #expect(sent[0].1 == sent[1].1)
    #expect(sent[1].1 != sent[2].1)
    #expect(sent[2].0.description == "Lock Screen widgets")
    #expect(!composer.isSubmitting)
  }

  @Test func invalidFormDoesNotSendAndQuotaIsReadable() async {
    let service = ControlledService()
    let composer = ComposerStore(service: service)
    #expect(!composer.hasUnsavedInput)
    composer.title = "   \n "
    #expect(!composer.hasUnsavedInput)
    #expect(await composer.submit() == nil)
    #expect(await service.submissions.isEmpty)
    composer.title = "Widgets"
    #expect(composer.hasUnsavedInput)
    composer.description = "More widgets"
    await service.setSubmitReplies([
      .failure(.api(statusCode: 403, code: "free_feedback_limit_reached", retryAfter: nil))
    ])
    #expect(await composer.submit() == nil)
    #expect(composer.errorMessage?.contains("feedback limit") == true)
  }
}

#if canImport(SwiftUI)
  @Suite struct ContrastTests {
    @Test func selectedPillColorsAlwaysMeetWCAGAA() {
      let iosLightBlue = Color(.sRGB, red: 0, green: 122.0 / 255.0, blue: 1, opacity: 1)
      let iosDarkBlue = Color(.sRGB, red: 10.0 / 255.0, green: 132.0 / 255.0, blue: 1, opacity: 1)
      let tints: [Color] = [
        .blue, iosLightBlue, iosDarkBlue, .indigo, .red, .orange, .yellow, .green, .mint,
        .purple, .cyan, .teal, .gray, .black, .white, .blue.opacity(0.45),
      ]
      for scheme in [ColorScheme.light, ColorScheme.dark] {
        var env = EnvironmentValues()
        env.colorScheme = scheme
        let surface: Color = scheme == .dark ? .black : .white
        let surfaceResolved = surface.resolve(in: env)
        for tint in tints {
          let pair = ContrastPalette.accessiblePillColors(for: tint, in: env, surface: surface)
          let bgLum = ContrastPalette.relativeLuminance(
            of: pair.background.resolve(in: env), over: surfaceResolved)
          let fgLum = ContrastPalette.relativeLuminance(
            of: pair.foreground.resolve(in: env), over: pair.background.resolve(in: env))
          let ratio = ContrastPalette.contrastRatio(bgLum, fgLum)
          #expect(ratio >= 4.5, "Contrast \(ratio) < 4.5 for tint \(tint) in \(scheme)")
        }
      }
    }
  }
#endif
