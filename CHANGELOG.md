# Changelog

All notable changes to `ShipNextKit` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.1.1] - 2026-12-29

### Fixed
- Reject vote responses that do not match the requested feedback ID or vote state.
- Ignore late vote results after a refresh removes a request, even if a later refresh restores the same ID.

## [1.1.0] - 2026-12-23

### Added
- **Default production API endpoint:** Added `ShipNextConfiguration.defaultBaseURL` (`https://api.shipnext.tech`) and defaulted `baseURL` on `ShipNextConfiguration.init(projectKey:baseURL:externalUserID:)` so host apps only need their `projectKey` for the hosted backend.
- **10-language localization:** Added built-in translations for `de`, `en`, `es`, `fr`, `it`, `ja`, `ko`, `pt-BR`, `vi`, and `zh-Hans`, with live SwiftUI `@Environment(\.locale)` reactivity across all views, statuses, categories, error descriptions, and localized number formatting.
- **Categorized feedback:** Added `FeedbackCategory` (`.feature`, `.bug`, `.other`) support across `FeedbackDraft`, `FeatureRequest`, `ShipNextClient.requests(status:category:limit:offset:)`, `FeedbackComposer`, and the board's toolbar category filter menu.
- **Custom service support in `ShipNextView`:** Added `ShipNextView(service:tint:showsCloseButton:)` for parity with `ShipNextBoard(service:tint:)`.
- **Unsaved draft protection:** Added a localized discard `.confirmationDialog` and interactive dismiss guard to `FeedbackComposer` when the user has entered a non-empty title or description.
- **Deleted-request detail state:** Added a localized `ContentUnavailableView` fallback in `RequestDetail` if a request is removed during refresh.
- **Singular/plural copy:** Added proper singular localization for `"1 vote"` (VoiceOver value) and `"Too many requests. Try again in 1 second."` across all 10 locales.

### Changed
- **Broader toolchain compatibility:** Lowered `Package.swift` `swift-tools-version` from `6.4` to `6.0` (Xcode 16+).
- **Native SwiftUI status filter scrolling:** Replaced the `UIHostingController`-based `HorizontalFilterScroll` wrapper with native SwiftUI `ScrollView(.horizontal)`, preserving content height and scroll bounce bounds while allowing `.preferredColorScheme`, `.environment(\.locale, ...)`, `.dynamicTypeSize`, and `.layoutDirection` to propagate cleanly with zero UIKit force unwraps.
- **WCAG AA contrast (>= 4.5:1):**
  - Selected `StatusFilters` pills resolve `tint` in the active SwiftUI `EnvironmentValues` to guarantee >= 4.5:1 contrast across light mode, dark mode, default `.blue`, and bright tints (such as `.yellow` or `.mint`), with bold weight on selected pills.
  - Upvoted `VoteButton` states now pair `.primary` labels with a `1.5pt` `tint` border and subtle tinted fill, plus `.isSelected` VoiceOver traits, and removed the unused `isPending` parameter.
- **Toolbar & HIG refinements:** Updated `ShipNextBoard` to use a borderless `line.3.horizontal.decrease` filter symbol and `.primaryAction` placement for the add button; updated `ShipNextView`'s close button to use `.cancellationAction`.
- **SwiftUI layout & performance:** Wrapped each `LazyVStack` row and divider in a single `VStack` for constant view count, cached `store.statusCounts` once per `StatusFilters` body, removed 20 `GeometryReader`s from `FeedbackSkeleton` in favor of a lightweight `Layout` + `@ScaledMetric` bar heights, and handled `accessibilityReduceMotion` dynamically via `.task(id: reduceMotion)`.
- **Demo app:** Removed the stale `onrender.com` URL from `Examples/ShipNextDemo/DemoApp.swift`; Debug builds now target `http://127.0.0.1:8000` (matching `Info-Debug.plist`) and Release builds target `ShipNextConfiguration.defaultBaseURL`.

### Fixed
- Localized the pagination limit error message in `BoardStore` across all 10 locales and pruned deleted records from `BoardStore` on refresh.
- Replaced hardcoded `"5,000"` and unformatted integers in `FeedbackComposer` character counters with locale-aware formatting.

## [1.0.0]

### Added
- Initial public release of `ShipNextKit` for iOS 17+ (and macOS 14+ unit tests).
- `ShipNextClient` actor, `ShipNextConfiguration`, `FeedbackService`, `FeatureRequest`, `FeedbackDraft`, `FeedbackPage`, `RequestStatus`, `VoterIdentity`, and structured `ShipNextError`.
- Bounded single-retry HTTP networking with `Idempotency-Key` support for feedback submissions.
- Optimistic coalesced voting that keeps vote buttons responsive during rapid taps, protects against stale refresh overwrites, and rolls back on failure.
- SwiftUI components: `ShipNextBoard`, `ShipNextView`, `RequestDetail`, `FeedbackComposer`, `StatusFilters`, `VoteButton`, and `FeedbackSkeleton`.
- `PrivacyInfo.xcprivacy` privacy manifest and `ShipNextDemo` example app.
