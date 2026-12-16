import SwiftUI
import Quackback

@main
struct QuackbackExampleApp: App {
    init() {
        Quackback.configure(QuackbackConfig(instanceUrl: URL(string: "http://localhost:3000")!))
        // Visitors start anonymous. To identify a signed-in user, fetch a token
        // signed by your backend and call Quackback.identify(ssoToken:).
        Quackback.on(.identify) { print("[Quackback] identify:", $0) }
        Quackback.on(.vote) { print("[Quackback] vote:", $0) }
        Quackback.on(.postCreated) { print("[Quackback] post created:", $0) }
        Quackback.showLauncher()
    }
    var body: some Scene { WindowGroup { ContentView() } }
}
