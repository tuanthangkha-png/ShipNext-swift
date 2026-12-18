# ShipNextKit

An **MIT-licensed Swift package** for **iOS 17+**, built with SwiftUI and Swift concurrency. No third-party dependencies. The board, request details, suggestion form, and voting controls use the Phase 1 backend API. The UI follows the ShipNext Figma designs, adapts to light and dark mode, and provides an English UI with Dynamic Type, VoiceOver, and Reduce Motion.

**Build requirements:** Xcode 27.2 / Swift 6.4 or later. The iOS deployment target is 17.0; the required build toolchain is separate from the minimum supported OS. macOS 14+ is supported for core unit tests only; the package does not provide a macOS UI.

## 1. Add the package to Xcode

### Local package

1. Open your iOS project and set its Deployment Target to **17.0** or later.
2. Choose **File → Add Package Dependencies… → Add Local…**.
3. Select the `ShipNextKit` directory containing `Package.swift`.
4. Add the **ShipNextKit** product to your app target.
5. Add `import ShipNextKit` to your SwiftUI source file.

### Git URL

Once the Phase 2 implementation has been pushed to the remote repository:

1. Choose **File → Add Package Dependencies…**.
2. Enter `https://github.com/tuanthangkha-png/ShipNext-swift.git`.
3. Select the branch containing Phase 2, or a version tag once a release is available.
4. Add the **ShipNextKit** product to your app target.

No release tag was created as part of this implementation. When using a local package, the demo app picks up your package changes without publishing a release.

## 2. Initialize the client once in your app

`baseURL` is the **server root**; do not append `/v1/requests`. `projectKey` is the public SDK key. Never embed an admin token in your app.

```swift
import ShipNextKit
import SwiftUI

@main
struct MyApp: App {
    private let setup: Result<ShipNextClient, Error>

    init() {
        setup = Result {
            guard let url = URL(string: "https://feedback.example.com") else {
                throw ShipNextError.configuration("Invalid server URL")
            }
            let configuration = try ShipNextConfiguration(
                projectKey: "YOUR_PROJECT_KEY",
                baseURL: url,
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

Without `externalUserID`, the SDK stores an anonymous UUID in `UserDefaults` and reuses it across app launches. When you supply an external ID, the SDK uses it without replacing the stored anonymous UUID. The ID must contain 1–128 visible ASCII characters, with no spaces or control characters; use a UUID, numeric ID, or stable backend identifier. When the signed-in user changes, create a new client and board. For example, apply `.id(accountID)` to the host view so SwiftUI discards the previous user's view state. The SDK does not request an email address or display name. Clearing app data may change the anonymous UUID; it does not establish a verified human identity.

## 3. Embed the UI

### Push from Settings with native back navigation

`ShipNextBoard` uses **your app's existing NavigationStack**, without creating a second stack:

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

For an app with multiple destinations, use your own route enum instead of `String`. The board registers a separate internal route type for request details and does not replace your host app's routes.

### Present as a sheet

`ShipNextView` includes its own NavigationStack and is suitable for a sheet or a dedicated tab:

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

```swift
TabView {
    ShipNextView(client: client, tint: .indigo)
        .tabItem { Label("Feedback", systemImage: "bubble.left") }
}
```

Both views accept a `tint`. They follow the system's light or dark appearance by default; the host can apply `.preferredColorScheme(.dark)` if needed. Fonts scale with Dynamic Type. The UI uses the device's real status bar and safe areas rather than drawing a status bar, Dynamic Island, or device frame. Open `BoardPreviews.swift` to preview light mode, dark mode, and large text without running the backend. The SDK includes English UI strings only. Dates and numbers use the system/app locale.

The initial load shows animated skeleton cards matching the board layout. They adapt to light/dark mode and stay static when Reduce Motion is enabled. Refreshing a populated cache keeps the existing cards visible.

On iOS 26 and later, the add button uses the system's tinted `.glassProminent` style. Earlier versions retain the custom circular button.

**Behavior:** the status filters scroll horizontally through All / Pending / Planned / In Progress / Done. Pull down to refresh. The SDK caches all requests and displays up to 20 matching requests at a time; **Load more** reveals the next cached items without a network call. Status filters and counts are computed locally from that cache. Tap a card's content to read its full description, or use its separate vote button to vote or remove a vote. The form requires a title of 1–120 Unicode scalars and a description of 1–5,000 Unicode scalars after trimming, matching backend validation. Submitting a request does not automatically vote for it.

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

The demo is configured with:

| Setting | Value |
|---|---|
| Server | `http://127.0.0.1:8000` |
| Project key | `sn_demo_local_only` |
| Demo target Bundle Identifier | `com.shipnext.demo` |
| Voter | An automatically generated UUID stored by the demo app |

The backend seed creates **four requests covering all four statuses**. Votes and feedback submitted through the demo are real records in the local database, viewable in TablePro. Figma and SwiftUI Preview content is sample design data and is not written to the database. Because the demo uses its own UUID, its vote selections may differ from those shown for `demo-voter-0` in Swagger.

If your host app uses a Bundle ID other than `com.shipnext.demo`, create its own project/key through the admin API or configure the local project to match that Bundle ID. Otherwise, the backend returns `403 bundle_id_mismatch`. Do not modify the SDK to spoof the Bundle ID.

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

iOS 17 supports exceptions for individual IP addresses. See Apple's documentation for [NSAllowsLocalNetworking](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsallowslocalnetworking) and [NSExceptionDomains](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsexceptiondomains). You do not need to disable ATS globally. The SDK does not modify your app's Info.plist. The demo uses a separate `Info-Debug.plist`; its Release configuration has no HTTP exception. For production, switch `baseURL` to HTTPS and remove development exceptions.

- **Simulator on the same Mac:** `127.0.0.1:8000` reaches the backend running on your Mac.
- **Physical iPhone:** `127.0.0.1` refers to the iPhone itself. Use your Mac's LAN IP, such as `http://192.168.1.10:8000`, and add an exception for that specific IP. Connect both devices to the same Wi-Fi network. Run Uvicorn with `--host 0.0.0.0` on a trusted development network and allow port 8000 through the firewall. The loopback binding used by `make run` will not accept connections from another device.
- For LAN connections, add `NSLocalNetworkUsageDescription` explaining the connection and grant Local Network permission if prompted. You do not need to expose the database port to the LAN.
- Production domains require valid HTTPS. Do not use a local IP or the demo key in production.

## 5. Build your own UI with the client

```swift
let page = try await client.requests(status: .planned, limit: 20, offset: 0)
let draft = try FeedbackDraft(title: "Widgets", description: "Add Home Screen widgets")
let submissionID = UUID() // Keep this key when retrying this exact draft.
let created = try await client.submit(draft, idempotencyKey: submissionID)
let voted = try await client.setVote(requestID: created.id, voted: true)
let unvoted = try await client.setVote(requestID: created.id, voted: false)
```

The composer defaults to `.feature`. To report a bug, pass `category: .bug` to `FeedbackDraft`. Use `.other` for general comments. Filter a custom list with `try await client.requests(category: .bug)`. The built-in board combines type and status filters locally.

`FeedbackCategory`, `FeatureRequest`, `FeedbackPage`, `FeedbackDraft`, `RequestStatus`, configuration, and error types are Sendable. The client is an actor; call it using async/await. You can provide a custom `URLSession` when creating the client. `ShipNextBoard(service:tint:)` accepts a `FeedbackService` if you need a different API adapter.

### Network delays, retries, and errors

- Each HTTP attempt has a 20-second timeout. The client retries **at most once**, with a short backoff, for a timeout, an interrupted connection, a host connection/DNS failure, or HTTP 500/502/503/504. Task cancellation stops retries.
- Feedback POST requests always include an `Idempotency-Key`. The form reuses the key when retrying unchanged, trimmed content and generates a new key when the content changes. While submitting, it disables submission and prevents form dismissal to avoid duplicate actions.
- Retry keys are kept for the current form session. Closing and reopening the form or restarting the app starts a new session. After an ambiguous network failure, retry within the same form before starting a new submission. Custom client integrations must retain the key themselves if retries need to survive app restarts.
- Voting sets an explicit boolean, so a retry does not toggle the vote again. The board updates optimistically, disables that request's vote button until the response arrives, and rolls back on failure. The list and detail screen share state; a late list response cannot overwrite a newer vote. After a timeout, the server may already have saved the vote; pull to refresh to synchronize.
- `ShipNextError.api(statusCode:code:retryAfter:)` preserves the backend error code. `403 free_feedback_limit_reached` displays a quota message while browsing and voting remain available. `429` is not automatically retried; the UI displays `Retry-After` when provided. The package does not include OAuth, admin, or billing flows.
- Opening or refreshing the board fetches All using `status=nil`, up to 100 rows per server page, until the complete collection is loaded. There are no status-specific or count requests. The SDK commits the complete cache together; changing a filter immediately uses that cache, including requests beyond the first server page. This trades startup download size and memory for instant local filtering. A failed refresh keeps the previous complete cache and offers a retry.
- The server's offset-based API is not a snapshot: other users' votes, submissions, or deletions can change rankings while the SDK downloads All. The SDK deduplicates request IDs and avoids reordering cards during voting. Pull to refresh to get the latest ranking. The server caps offsets at 100000.

## 6. Run tests

From the `ShipNextKit` directory:

```sh
swift test
xcodebuild -scheme ShipNextKit \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/ShipNextKit-iOS-build \
  IPHONEOS_DEPLOYMENT_TARGET=17.0 CODE_SIGNING_ALLOWED=NO build
```

`swift test` runs offline and does not access the database. Tests cover exact headers, queries, and payloads; mixed JSON key conventions; timestamps; anonymous UUID persistence; validation; quota/rate-limit errors; retries and cancellation; pagination; stale filter/vote responses; rollback; and form idempotency. The Xcode build also checks the UI against deployment target 17.0; macOS unit tests alone do not compile the iOS-only SwiftUI views.

For manual testing in the demo, open a request and navigate back, vote and remove a vote from both screens, scroll the status filters, submit a suggestion, switch light/dark mode, increase the text size, and stop the backend to check error handling and retries. No additional external service is required.

## 7. Structure and scope

```text
Sources/ShipNextKit/
  Core/           Models, configuration, identity, errors
  Networking/     Actor client and service/transport contracts
  Board/          State, board, filters, rows, details, voting
  Composer/       State and feedback submission form
  Resources/      English strings and privacy manifest
  PreviewContent/ SwiftUI Preview fixtures, Debug only
Tests/ShipNextKitTests/
Examples/ShipNextDemo/
```

The SDK does not call admin endpoints or store admin tokens. It does not include chat/comment threads, WebSockets, Keychain sessions, or push notifications. Bundle ID validation checks project configuration and ordinary key reuse; it is not App Attest. The backend determines Free/Lifetime access. Phase 2 does not receive plan information from the API, so automatic branding enforcement is not implemented. The backend still enforces the Free feedback limit.

The package includes `PrivacyInfo.xcprivacy`, declaring app-container-only UserDefaults access (`CA92.1`), user IDs, and feedback content used for app functionality, with no tracking. Data is conservatively declared as linked because the host may provide an `externalUserID`. The host should describe data sent to its backend in its privacy policy and App Privacy disclosures. See Apple's [required reason API documentation](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons).
