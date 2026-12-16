import SwiftUI

@main
struct OctamidsyxApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Octamidsyx", id: "main") {
            ContentView(store: delegate.store)
        }
        .windowResizability(.contentSize)
    }
}

/// Keeps the app from quitting halfway through an upload without asking.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = UploadStore()

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard store.isSending else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "Stop the upload and quit?"
        alert.informativeText = UploadStore.interruptedAdvice
        alert.addButton(withTitle: "Keep sending")
        alert.addButton(withTitle: "Stop and quit")
        return alert.runModal() == .alertSecondButtonReturn ? .terminateNow : .terminateCancel
    }
}
