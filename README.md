# ShipNextKit

An **MIT-licensed Swift package** for **iOS 17+**, built with SwiftUI and Swift concurrency with zero third-party dependencies. ShipNextKit provides an in-app feedback board, categorized submissions, optimistic coalesced voting, and request details backed by the ShipNext API. The UI adapts to light and dark mode, WCAG AA contrast across custom tints, Dynamic Type, VoiceOver, Reduce Motion, and **10 built-in languages** with live SwiftUI `@Environment(\.locale)` support.

**Requirements:** Swift 6.0+ (Xcode 16+) and iOS 17.0+. macOS 14+ is supported for running core unit tests; the package does not provide a macOS UI.

**Website:** [shipnext.tech](https://shipnext.tech) · **Docs:** [shipnext.tech/documentation](https://shipnext.tech/documentation)

## 1. Add the package to Xcode

### Swift Package Manager (Git URL)

1. Open your iOS project and set its Deployment Target to **17.0** or later.
2. Choose **File → Add Package Dependencies…**.
3. Enter `https://github.com/tuanthangkha-png/ShipNext-swift.git`.
4. Select **Up to Next Major Version** starting from `1.1.0` (or the latest release tag).
5. Add the **ShipNextKit** product to your app target and `import ShipNextKit` in your SwiftUI files.

### Local package

1. Choose **File → Add Package Dependencies… → Add Local…**.
2. Select the `ShipNextKit` directory containing `Package.swift`.
3. Add the **ShipNextKit** product to your app target.

## 2. Initialize the client once in your app

`baseURL` defaults to `ShipNextConfiguration.defaultBaseURL` (`https://api.shipnext.tech`), so production apps only need their public `projectKey`. For self-hosted or local development servers, pass a custom `baseURL` (server root without `/v1`). Never embed an admin token in your app.

```swift
import ShipNextKit
import SwiftUI

@main
struct MyApp: App {
    private let setup: Result<ShipNextClient, Error>

    init() {
        setup = Result {
            let configuration = try ShipNextConfiguration(
                projectKey: "YOUR_PROJECT_KEY",
                // Optional: defaults to https://api.shipnext.tech (ShipNextConfiguration.defaultBaseURL).
                // Pass a custom URL only for self-hosted or local development backends.
                externalUserID: nil // Optional: supply your stable user ID instead.
            )
            return ShipNextClient(configuration: configuration)
        }
    }

    var body: some Scene {
        WindowGroup {
            switch setup {
            case let .success(client):
                ShipNextView(client: client)
            case let .failure(error):
                ContentUnavailableView(
                    "Configuration error",
                    systemImage: "exclamationmark.triangle",
                    description: Text(error.localizedDescription)
                )
            }
        }
    }
}
```

Create the configuration on the main actor, as you normally would in an app or SwiftUI context. The SDK reads `Bundle.main.bundleIdentifier` automatically and does not expose a Bundle ID override. Every request includes `X-Project-Key`, `X-Bundle-ID`, and `X-Voter-ID`.

Without `externalUserID`, the SDK stores an anonymous UUID in `UserDefaults` and reuses it across app launches. When you supply an external ID, the SDK uses it without replacing the stored anonymous UUID. The ID must contain 1–128 visible ASCII characters, with no spaces or control characters; use a UUID, numeric ID, or stable backend identifier. When the signed-in user changes, create a new client and board (for example, apply `.id(accountID)` to the host view so SwiftUI discards the previous user's view state). The SDK does not request an email address or display name. Clearing app data may change the anonymous UUID; it does not establish a verified human identity.

## 3. Embed the UI

### Push from Settings with native back navigation

`ShipNextBoard` uses **your app's existing `NavigationStack`**, without creating a second stack:

```swift
struct SettingsView: View {
    let client: ShipNextClient

    var body: some View {
        NavigationStack {
            List {
                NavigationLink("Feedback & Features", value: "feedback")
            }
            .navigationTitle("Settings")
            .navigationDestination(for: String.self) { _ in
                ShipNextBoard(client: client)
            }
        }
    }
}
```

For an app with multiple destinations, use your own route enum instead of `String`. The board registers a separate internal route type for request details and does not replace your host app's routes. If your enclosing `NavigationStack` binds to a `path`, use `NavigationPath` (or `.navigationDestination(isPresented:)`) rather than a homogeneous `[Route]` array so the board can push its internal request-detail route.

### Present as a sheet

`ShipNextView` includes its own `NavigationStack` and is suitable for a sheet or a dedicated tab:

```swift
struct HelpView: View {
    let client: ShipNextClient
    @State private var feedbackPresented = false

    var body: some View {
        Button("Feedback") { feedbackPresented = true }
            .sheet(isPresented: $feedbackPresented) {
                ShipNextView(client: client, showsCloseButton: true)
            }
    }
}
```

### Dedicated tab and custom tint

On iOS 18+, use SwiftUI's `Tab` API (on iOS 17, use `.tabItem` instead):

```swift
TabView {
    Tab("Feedback", systemImage: "bubble.left") {
        ShipNextView(client: client, tint: .indigo)
    }
}
```

Both `ShipNextBoard` and `ShipNextView` accept either a `ShipNextClient` or a custom `FeedbackService`, along with an optional `tint` (defaulting to `.blue`). Selected filter pills and upvoted states adapt automatically to maintain WCAG AA (>= 4.5:1) contrast in both light and dark modes for any `tint`. Views follow the system's appearance by default; host apps can apply `.preferredColorScheme`, `.environment(\.locale, ...)`, or `.dynamicTypeSize` and all controls—including horizontal status filters—inherit them cleanly.

### Supported languages (10 built-in localizations)

ShipNextKit ships with complete UI, category, status, validation, and error translations in **10 languages**:

- English (`en`, default)
- German (`de`)
- Spanish (`es`)
- French (`fr`)
- Italian (`it`)
- Japanese (`ja`)
- Korean (`ko`)
- Portuguese — Brazil (`pt-BR`)
- Vietnamese (`vi`)
- Simplified Chinese (`zh-Hans`)

Numbers, character counters, and relative timestamps respect the active SwiftUI `@Environment(\.locale)`.

### Feedback categories, board UX, and skeleton loading

- **Categories:** Users can categorize submissions as **Feature** (`.feature`), **Bug** (`.bug`), or **Other** (`.other`) in the composer and filter by category from the board toolbar menu. Category and status filters compose locally with zero extra network calls.
- **Status filters & pagination:** The status strip scrolls horizontally through All / Pending / Planned / In Progress / Done. Pull down to refresh. The SDK caches the complete request list and renders 20 matching items at a time; **Load more** reveals additional cached items locally.
- **Composer guard & validation:** The composer requires a title of 1–120 Unicode scalars and a description of 1–5,000 Unicode scalars after trimming, matching backend validation. Trying to dismiss with unsaved input prompts a discard confirmation dialog. Submitting a request does not automatically vote for it.
- **Loading & adaptive chrome:** Initial load renders `@ScaledMetric`-aware skeleton cards that respect Reduce Motion dynamically via `.task(id: reduceMotion)`. Refreshing a populated cache keeps existing cards visible. On iOS 26+, the add button uses `.glassProminent`; earlier iOS versions use a high-contrast circular tinted button. Open `BoardPreviews.swift` to preview light mode, dark mode, and large text without running a backend.

## 4. Test with the local backend

### Quick start with the included demo app

1. Start Docker or OrbStack.
2. In Terminal:

```sh
cd "../Backend" # From the ShipNextKit directory.
# First run: create .venv, install requirements, and create .env as described in the backend README.
make db
make migrate
make seed
make run
```

3. Open `Examples/ShipNextDemo/ShipNextDemo.xcodeproj`.
4. Select the **ShipNextDemo** scheme and an iPhone Simulator, then run the app.
5. Open **Settings → Feedback & Features**.

The demo automatically targets `http://127.0.0.1:8000` in **Debug** builds and `ShipNextConfiguration.defaultBaseURL` (`https://api.shipnext.tech`) in **Release** builds:

| Setting | Debug Value |
|---|---|
| Server | `http://127.0.0.1:8000` |
| Project key | `sn_demo_local_only` |
| Demo target Bundle Identifier | `com.shipnext.demo` |
| Voter | An automatically generated UUID stored by the demo app |

The backend seed creates **four requests covering all four statuses**. Votes and feedback submitted through the demo are real records in the local database. If your host app uses a Bundle ID other than `com.shipnext.demo`, create its own project/key through the admin API or configure the local project to match that Bundle ID; otherwise the backend returns `403 bundle_id_mismatch`.

### Local HTTP and Info.plist on iOS 17+

Add the following to your app target's `Info.plist` for the **Debug configuration only**:

```xml
<key>NSAppTransportSecurity</key>
<dict>
    <key>NSAllowsLocalNetworking</key>
    <true/>
    <key>NSExceptionDomains</key>
    <dict>
        <key>127.0.0.1</key>
        <dict>
            <key>NSExceptionAllowsInsecureHTTPLoads</key>
            <true/>
        </dict>
    </dict>
</dict>
```

iOS 17 supports exceptions for individual IP addresses. See Apple's documentation for [NSAllowsLocalNetworking](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsallowslocalnetworking) and [NSExceptionDomains](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsexceptiondomains). The demo uses a separate `Info-Debug.plist`; its Release configuration has no HTTP exception.

- **Simulator on the same Mac:** `127.0.0.1:8000` reaches the backend running on your Mac.
- **Physical iPhone:** Use your Mac's LAN IP (for example `http://192.168.1.10:8000`) with a domain exception and `NSLocalNetworkUsageDescription`, running Uvicorn with `--host 0.0.0.0` on a trusted network.
- **Production:** Omit `baseURL` to use `https://api.shipnext.tech` (or supply your own HTTPS server root) and remove development exceptions.

## 5. Build your own UI with the client

```swift
let page = try await client.requests(status: .planned, category: .feature, limit: 20, offset: 0)
let draft = try FeedbackDraft(
    title: "Widgets",
    description: "Add Home Screen widgets",
    category: .feature
)
let submissionID = UUID() // Keep this key when retrying this exact draft.
let created = try await client.submit(draft, idempotencyKey: submissionID)
let voted = try await client.setVote(requestID: created.id, voted: true)
let unvoted = try await client.setVote(requestID: created.id, voted: false)
```

`FeedbackDraft` defaults to `category: .feature`. Pass `.bug` for bug reports or `.other` for general feedback. Filter custom lists with `try await client.requests(category: .bug)`.

`FeedbackCategory`, `FeatureRequest`, `FeedbackPage`, `FeedbackDraft`, `RequestStatus`, `ShipNextConfiguration`, and `ShipNextError` are `Sendable`. `ShipNextClient` is an `actor`; call it using async/await. You can provide a custom `URLSession` when creating the client, or pass a custom `FeedbackService` to `ShipNextBoard(service:tint:)` or `ShipNextView(service:tint:showsCloseButton:)`.

### Network delays, retries, coalesced voting, and errors

- **Bounded retries:** Each HTTP attempt has a 20-second timeout. The client retries **at most once**, with a short backoff, for timeouts, interrupted connections, host/DNS failures, or HTTP 500/502/503/504. Task cancellation stops retries immediately.
- **Idempotent submissions:** Feedback POST requests always include an `Idempotency-Key`. The composer reuses the key when retrying unchanged trimmed content (including category) and generates a fresh key when content changes. While submitting, submission is disabled and dismissal is locked to prevent duplicate actions.
- **Optimistic coalesced voting:** Voting sends an explicit boolean (`voted: true/false`), never a blind toggle. Tapping a vote button updates the UI immediately without locking the control; rapid taps while a network call is in flight coalesce into at most one follow-up sync for the user's latest desired state. Older failures never undo a newer tap, list and detail views share state, and stale refresh responses cannot overwrite confirmed or in-flight votes.
- **Structured errors:** `ShipNextError.api(statusCode:code:retryAfter:)` preserves the backend error code. `403 free_feedback_limit_reached` displays a quota message while browsing and voting remain available. `429` is not retried automatically; the UI formats `Retry-After` using singular/plural localized copy.
- **Full-cache local filtering:** Opening or refreshing the board fetches all requests (`status=nil`, up to 100 per server page) and commits the snapshot atomically so category/status filters and badge counts never mix partial pages. Failed refreshes preserve the previous cache and offer a retry. The server caps offsets at 100,000.

## 6. Run tests

From the `ShipNextKit` directory:

```sh
swift test
xcodebuild -scheme ShipNextKit \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/ShipNextKit-iOS-build \
  IPHONEOS_DEPLOYMENT_TARGET=17.0 CODE_SIGN_ALLOWED=NO build
```

`swift test` runs offline without a backend and covers HTTP headers, queries, payloads, mixed JSON keys, timestamps, anonymous UUID persistence, default API configuration, input validation, quota/rate-limit errors, retries and cancellation, pagination, stale refresh protection, coalesced vote rollback, WCAG AA contrast ratios, and 10-language localization parity. The `xcodebuild` command additionally compiles all iOS-only SwiftUI views against iOS 17.0.

## 7. Structure and scope

```text
Sources/ShipNextKit/
  Core/           Models, categories, configuration, identity, errors
  Networking/     Actor client and service/transport contracts
  Board/          State, board, filters, rows, details, voting, theme/contrast
  Composer/       State and feedback submission form
  Resources/      10-language .lproj localizations and privacy manifest
  PreviewContent/ SwiftUI Preview fixtures, Debug only
Tests/ShipNextKitTests/
Examples/ShipNextDemo/
```

The SDK does not call admin endpoints or store admin tokens, and does not include chat threads, WebSockets, Keychain sessions, or push notifications. Bundle ID validation checks project configuration and ordinary key reuse; it is not App Attest.

The package includes `PrivacyInfo.xcprivacy`, declaring app-container-only `UserDefaults` access (`CA92.1`), user IDs, and feedback content used for app functionality, with no tracking. Data is conservatively declared as linked because the host may provide an `externalUserID`. Hosts should describe data sent to their backend in their privacy policy and App Privacy disclosures. See Apple's [required reason API documentation](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons).
