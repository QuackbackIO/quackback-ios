import SwiftUI
import Quackback

struct ContentView: View {
    var body: some View {
        VStack(spacing: 20) {
            Text("Quackback Example").font(.largeTitle)
            Button("Open Feedback") { Quackback.open() }.buttonStyle(.borderedProminent)
            Button("Suggest a feature") { Quackback.open(view: .newPost, board: "feature-requests") }.buttonStyle(.bordered)
        }.padding()
    }
}
