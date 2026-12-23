#if os(iOS)
  import SwiftUI

  /// Feedback board for an existing NavigationStack. Native back navigation belongs to the host app.
  @MainActor
  public struct ShipNextBoard: View {
    @State private var store: BoardStore
    @State private var isComposing = false
    @State private var submissionNotice = false
    @Environment(\.self) private var environment
    private let service: any FeedbackService
    private let tint: Color

    public init(client: ShipNextClient, tint: Color = .blue) {
      self.init(service: client, tint: tint)
    }

    /// Use a custom FeedbackService for previews or a host-provided API adapter.
    public init(service: any FeedbackService, tint: Color = .blue) {
      self.service = service
      self.tint = tint
      _store = State(initialValue: BoardStore(service: service))
    }

    public var body: some View {
      VStack(spacing: 0) {
        StatusFilters(store: store, tint: tint)
        ScrollView {
          VStack(spacing: 18) {
            content
            if !store.items.isEmpty { pagination }
          }
          .padding(.horizontal, 18)
          .padding(.top, 12)
          .padding(.bottom, 24)
          .frame(maxWidth: 680)
          .frame(maxWidth: .infinity)
        }
        .refreshable {
          await store.refresh()
        }
      }
      .background(ShipNextTheme.background)
      .tint(tint)
      .navigationTitle(Text("Feedback", bundle: .module))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Menu {
            Picker(selection: Binding(get: { store.selectedCategory }, set: store.selectCategory)) {
              Text("All", bundle: .module).tag(FeedbackCategory?.none)
              ForEach(FeedbackCategory.allCases) { category in
                Text(category.titleKey, bundle: .module).tag(Optional(category))
              }
            } label: {
              Text("Feedback type", bundle: .module)
            }
          } label: {
            if let category = store.selectedCategory {
              Text(category.titleKey, bundle: .module).font(.subheadline.weight(.medium))
            } else {
              Image(systemName: "line.3.horizontal.decrease")
            }
          }
          .accessibilityLabel(Text("Feedback type", bundle: .module))
          .accessibilityValue(
            store.selectedCategory.map { Text($0.titleKey, bundle: .module) }
              ?? Text("All", bundle: .module)
          )
        }
        ToolbarItem(placement: .primaryAction) {
          if #available(iOS 26.0, macOS 26.0, *) {
            Button {
              isComposing = true
            } label: {
              Label {
                Text("Send feedback", bundle: .module)
              } icon: {
                Image(systemName: "plus")
              }
              .labelStyle(.iconOnly)
            }
            .buttonStyle(.glassProminent)
            .tint(tint)
          } else {
            let addColors = ContrastPalette.accessiblePillColors(
              for: tint, in: environment, surface: ShipNextTheme.background)
            Button {
              isComposing = true
            } label: {
              Label {
                Text("Send feedback", bundle: .module)
              } icon: {
                Image(systemName: "plus")
              }
              .labelStyle(.iconOnly)
              .font(.title3)
              .foregroundStyle(addColors.foreground)
              .frame(width: 40, height: 40)
              .background(addColors.background, in: .circle)
              .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
          }
        }
      }
      .navigationDestination(for: RequestRoute.self) { route in
        RequestDetail(id: route.id, store: store, tint: tint)
      }
      .sheet(isPresented: $isComposing) {
        FeedbackComposer(service: service) { request in
          store.didSubmit(request)
          submissionNotice = true
          Task {
            await store.refresh()
          }
        }
        .tint(tint)
      }
      .alert(Text("Vote could not be saved", bundle: .module), isPresented: voteErrorPresented) {
        Button {
          store.voteError = nil
        } label: {
          Text("OK", bundle: .module)
        }
      } message: {
        Text(store.voteError ?? "")
      }
      .alert(Text("Thanks for your feedback!", bundle: .module), isPresented: $submissionNotice) {
        Button {
        } label: {
          Text("OK", bundle: .module)
        }
      } message: {
        Text("Your request is now Pending.", bundle: .module)
      }
      .task {
        if !store.hasLoaded { await store.refresh() }
      }
    }

    private var voteErrorPresented: Binding<Bool> {
      Binding(get: { store.voteError != nil }, set: { if !$0 { store.voteError = nil } })
    }

    @ViewBuilder private var content: some View {
      if store.showsSkeleton {
        FeedbackSkeleton()
      } else if store.items.isEmpty {
        if let error = store.loadError {
          ContentUnavailableView {
            Label {
              Text("Could not load requests", bundle: .module)
            } icon: {
              Image(systemName: "wifi.exclamationmark")
            }
          } description: {
            Text(error)
          } actions: {
            Button {
              Task { await store.retryLoad() }
            } label: {
              Text("Try again", bundle: .module)
            }
          }
        } else {
          ContentUnavailableView {
            Label {
              Text("No requests yet", bundle: .module)
            } icon: {
              Image(systemName: "bubble.left.and.text.bubble.right")
            }
          } description: {
            Text("Send feedback or try another filter.", bundle: .module)
          } actions: {
            Button {
              isComposing = true
            } label: {
              Text("Send feedback", bundle: .module)
            }
          }
        }
      } else {
        let items = store.items
        let lastID = items.last?.id
        LazyVStack(spacing: 0) {
          ForEach(items) { request in
            VStack(spacing: 0) {
              RequestRow(request: request, tint: tint) {
                Task { await store.toggleVote(request.id) }
              }
              if request.id != lastID { Divider().padding(.leading, 18) }
            }
          }
        }
        .background(ShipNextTheme.card, in: .rect(cornerRadius: 24))
        .clipShape(.rect(cornerRadius: 24))
      }
    }

    @ViewBuilder private var pagination: some View {
      if let error = store.loadError {
        VStack(spacing: 8) {
          Text(error).font(.footnote).foregroundStyle(.secondary)
          Button {
            Task { await store.retryLoad() }
          } label: {
            Text("Try again", bundle: .module)
          }
          .frame(minHeight: 44)
        }
      } else if store.canLoadMore {
        Button {
          store.loadMore()
        } label: {
          Text("Load more", bundle: .module)
        }
        .frame(minHeight: 44)
      }
    }
  }
#endif
