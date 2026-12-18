import SwiftUI
import UniformTypeIdentifiers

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
        // onDrop with .fileURL: dropDestination(for: URL.self) does not receive Finder file drops on macOS.
        .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
            guard !store.isSending, let provider = providers.first else { return false }
            _ = provider.loadDataRepresentation(for: .fileURL) { data, _ in
                guard let data, let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                DispatchQueue.main.async {
                    let chosen = DropRule.fileToChoose(from: [url], isSending: store.isSending)
                    if let chosen { store.choose(chosen) }
                }
            }
            return true
        }
        .preferredColorScheme(.light)
        .alert(
            "The upload did not finish",
            isPresented: Binding(get: { store.failure != nil }, set: { if !$0 { store.failure = nil } }),
            actions: { Button("OK") {} },
            message: { Text(store.failure ?? "") })
    }
}
