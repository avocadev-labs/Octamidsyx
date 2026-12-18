import SwiftUI

struct ContentView: View {
    @ObservedObject var store: UploadStore
    @State private var isTargeted = false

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
        .overlay { if isTargeted && !store.isSending { DropOverlay() } }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = DropRule.fileToChoose(from: urls, isSending: store.isSending) else { return false }
            store.choose(url)
            return true
        } isTargeted: {
            isTargeted = $0
        }
        .preferredColorScheme(.light)
        .alert(
            "The upload did not finish",
            isPresented: Binding(get: { store.failure != nil }, set: { if !$0 { store.failure = nil } }),
            actions: { Button("OK") {} },
            message: { Text(store.failure ?? "") })
    }
}
