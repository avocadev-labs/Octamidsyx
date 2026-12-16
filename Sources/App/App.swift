import Combine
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
    private var screenChanges: AnyCancellable?
    private var mayQuit = false

    /// The window cannot be closed during an upload; quitting asks first.
    func applicationDidFinishLaunching(_ notification: Notification) {
        screenChanges = store.$screen.sink { screen in
            let isSending = if case .sending = screen { true } else { false }
            for window in NSApp.windows where window.styleMask.contains(.titled) {
                window.standardWindowButton(.closeButton)?.isEnabled = !isSending
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard store.isSending, !mayQuit, let window = NSApp.windows.first(where: \.isVisible) else {
            return .terminateNow
        }
        let alert = NSAlert()
        alert.messageText = "Stop the upload and quit?"
        alert.informativeText = UploadStore.interruptedAdvice
        alert.addButton(withTitle: "Keep sending")
        alert.addButton(withTitle: "Stop and quit")
        alert.beginSheetModal(for: window) { [weak self] answer in
            guard answer == .alertSecondButtonReturn else { return }
            self?.mayQuit = true
            NSApp.terminate(nil)
        }
        return .terminateCancel
    }
}
