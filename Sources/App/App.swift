import Combine
import SwiftUI

@main
struct OctamidisyxApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Octamidisyx", id: "main") {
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
    private var mainWindow: NSWindow? { NSApp.windows.first { $0.styleMask.contains(.titled) } }

    /// The window cannot be closed during an upload; quitting asks first.
    func applicationDidFinishLaunching(_ notification: Notification) {
        screenChanges = store.$screen.sink { [weak self] screen in
            let isSending = if case .sending = screen { true } else { false }
            self?.mainWindow?.standardWindowButton(.closeButton)?.isEnabled = !isSending
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard store.isSending, !mayQuit, let window = mainWindow else { return .terminateNow }
        guard window.attachedSheet == nil else { return .terminateCancel }
        sender.unhide(nil)
        window.deminiaturize(nil)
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
