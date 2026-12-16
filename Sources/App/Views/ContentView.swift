import SwiftUI

struct ContentView: View {
    @ObservedObject var store: UploadStore

    var body: some View {
        Group {
            switch store.screen {
            case .ready: ReadyView(store: store)
            case .sending(let progress): SendingView(progress: progress, stop: store.stop)
            case .finished(let messages): FinishedView(messages: messages, again: store.reset)
            }
        }
        .font(.system(size: 14))
        .foregroundStyle(Theme.ink)
        .padding(24)
        .frame(width: 520, height: 556)
        .background(Theme.window)
        .preferredColorScheme(.light)
        .alert(
            "The upload did not finish",
            isPresented: Binding(get: { store.failure != nil }, set: { if !$0 { store.failure = nil } }),
            actions: { Button("OK") {} },
            message: { Text(store.failure ?? "") })
    }
}
