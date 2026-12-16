# Quackback iOS SDK

Embed the [Quackback](https://quackback.io) feedback widget in your iOS app with a floating launcher button or programmatic open/close.

## Requirements

- iOS 15+
- Swift 5.9+

## Installation

### Swift Package Manager

Add the package in Xcode: **File > Add Package Dependencies**, then enter the repository URL:

```
https://github.com/QuackbackIO/quackback-ios
```

Or add it directly to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/QuackbackIO/quackback-ios", from: "0.1.0"),
],
targets: [
    .target(name: "YourApp", dependencies: ["Quackback"]),
]
```

## Quick start

```swift
import Quackback

// 1. Configure once at app startup
Quackback.configure(QuackbackConfig(
    instanceUrl: URL(string: "https://feedback.yourapp.com")!
))

// 2. Identify the signed-in user with a token from your backend
Quackback.identify(ssoToken: tokenFromYourBackend)

// 3. Show the floating launcher button
Quackback.showLauncher()

// 4. On logout
Quackback.logout()
```

Visitors who are not identified use the widget anonymously, and are asked for an email the first time they post.

## Identifying users

Identification is verified: the widget only accepts a JWT signed by your backend. Sign it with HS256 using the widget secret from **Admin > Settings > Widget**, with these claims:

| Claim | Required | Description |
|-------|----------|-------------|
| `sub` (or `id`) | yes | Your user ID |
| `email` | yes | The user's email |
| `exp` | recommended | Expiry, in seconds since the epoch. Tokens without it are refused when the workspace requires token expiry. |
| `name` | no | Display name |
| `avatarURL` | no | Avatar image URL |

Mint a fresh token when you call `identify`: the widget starts loading in the background straight away and sends the token as soon as it is ready. Keep the widget secret on your server. Never ship it in your app. See the [Identify users guide](https://quackback.io/docs/widget/identify-users) for server examples.

To learn whether identification worked, listen for `.identify`:

```swift
Quackback.on(.identify) { data in
    if data["success"] as? Bool != true {
        print("Identify failed:", data["error"] ?? "")
    }
}
```

You can also pass the token when configuring:

```swift
Quackback.configure(config, identity: .ssoToken(tokenFromYourBackend))
```

## API

| Method | Description |
|--------|-------------|
| `Quackback.configure(_ config: QuackbackConfig, identity: Identity? = nil)` | Set up the SDK, optionally identifying the user in the same call. |
| `Quackback.identify(ssoToken:)` | Identify the current user with a token signed by your backend. |
| `Quackback.identify()` | Start an anonymous session explicitly. |
| `Quackback.logout()` | Clear the current user identity. |
| `Quackback.metadata(_:)` | Attach session metadata (`[String: String?]`) to feedback. Pass `nil` values to remove keys. |
| `Quackback.open(view:title:board:)` | Open the feedback panel. All parameters are optional. See [Open options](#open-options). |
| `Quackback.close()` | Dismiss the feedback panel. |
| `Quackback.showLauncher()` | Add the floating launcher button to the key window. |
| `Quackback.hideLauncher()` | Remove the floating launcher button. |
| `Quackback.on(_:handler:) -> EventToken` | Subscribe to a widget event. Returns a token for removal. |
| `Quackback.off(_ token: EventToken)` | Unsubscribe a listener. |
| `Quackback.destroy()` | Tear down the SDK entirely (WebView, launcher and all listeners). |

Every method can be called from any thread: the work runs on the main thread, in the order the calls were made on each thread, and listeners are called on the main thread. Call `configure` first; other calls made before it are ignored. Calls made before the widget has loaded are sent once it is ready, and if the widget cannot load (offline, for example) it tries again the next time the panel opens.

### QuackbackConfig

```swift
QuackbackConfig(
    instanceUrl: URL,                             // required: your Quackback instance URL
    placement: QuackbackPosition = .bottomRight,  // .bottomRight | .bottomLeft
    locale: String? = nil                         // BCP-47 locale, e.g. "fr", "de"
)
```

The widget's colors and light or dark mode come from your widget settings in Quackback.

### Metadata

Attach key-value context to the widget session. It is stored on posts created through the widget. Each call updates the keys you pass and keeps the others. Call it after `configure`.

```swift
Quackback.metadata(["page": "/settings", "app_version": "2.4.1"])
// Pass nil to remove a key:
Quackback.metadata(["page": nil])
```

### Open options

```swift
Quackback.open()                                                            // home
Quackback.open(view: .newPost, title: "Bug: crash on save", board: "bugs")  // new-post form
Quackback.open(view: .changelog)                                            // changelog
```

`title` and `board` apply to `.newPost`. `board` is a board slug.

## Events

```swift
let token = Quackback.on(.vote) { data in
    print("Vote on", data["postId"] ?? "", "voted:", data["voted"] ?? "")
}

// Remove the listener when no longer needed
Quackback.off(token)
```

| Event | Payload keys | Description |
|-------|-------------|-------------|
| `.ready` | none | The widget has loaded. |
| `.identify` | `success`, `user`, `anonymous`, `error` | Result of `identify` or `logout`. |
| `.vote` | `postId`, `voted`, `voteCount` | The user voted or removed a vote. |
| `.postCreated` | `id`, `title`, `board` (`id`, `name`, `slug`), `statusId` | The user posted new feedback. |
| `.commentCreated` | `postId`, `commentId`, `parentId` | The user commented on a post. |
| `.emailSubmitted` | `email` | An anonymous user gave their email. |
| `.navigate` | `url` | The widget opened an external link. The SDK opens it in the browser. |
| `.close` | none | The user closed the panel. The panel dismisses automatically. |

## License

MIT
