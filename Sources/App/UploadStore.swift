import Foundation

/// What the chosen file turned out to be.
enum FileCheck {
    case none
    case ready(FirmwareFile)
    case refused(title: String, text: String)
}

/// State and actions of the one window.
@MainActor
final class UploadStore: ObservableObject {
    enum Screen: Equatable {
        case ready
        case sending(UploadProgress)
        case finished(messages: Int)
    }

    static let interruptedAdvice =
        "The Octatrack may not start normally. Open its startup menu again and send the whole file from the beginning."

    @Published private(set) var screen = Screen.ready
    @Published private(set) var recentFiles = RecentFiles.load()
    @Published private(set) var file: URL?
    @Published private(set) var check = FileCheck.none
    @Published private(set) var destinations: [MIDIDestination] = []
    @Published var destinationID: MIDIDestination.ID?
    @Published var speed = UploadSpeed.normal
    @Published var isOctatrackWaiting = false
    @Published var failure: String?

    private static let largestFile = 8_000_000
    private var outputs: MIDIOutputs?
    private var upload: Task<Void, Never>?

    init() {
        do {
            outputs = try MIDIOutputs(onChange: { [weak self] in Task { @MainActor in self?.refreshDestinations() } })
        } catch {
            failure = "macOS did not give access to MIDI. Restart the Mac and try again."
        }
        refreshDestinations()
        if let first = recentFiles.first { choose(first) }
    }

    var isSending: Bool {
        if case .sending = screen { true } else { false }
    }

    var canSend: Bool {
        guard case .ready = check else { return false }
        return isOctatrackWaiting && destinationID != nil && !isSending
    }

    /// Reads and checks `url`, and remembers it when it can be sent.
    func choose(_ url: URL) {
        file = url
        isOctatrackWaiting = false
        check = Self.inspect(url)
        if case .ready = check { recentFiles = RecentFiles.add(url) }
    }

    func send() {
        guard canSend, case .ready(let firmware) = check, let outputs,
            let destination = destinations.first(where: { $0.id == destinationID })
        else { return }
        let messages = firmware.messages
        let pace = speed.bytesPerSecond
        let sink = outputs.sink(to: destination)
        let seconds = Int(Double(messages.reduce(0) { $0 + $1.count }) / pace)
        screen = .sending(UploadProgress(sentMessages: 0, totalMessages: messages.count, secondsLeft: seconds))
        upload = Task {
            let activity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .idleSystemSleepDisabled, .latencyCritical], reason: "Sending firmware")
            defer { ProcessInfo.processInfo.endActivity(activity) }
            do {
                try await sendShowingProgress(messages, bytesPerSecond: pace, to: sink)
                screen = .finished(messages: messages.count)
            } catch is CancellationError {
                reset()
            } catch {
                reset()
                failure = Self.explain(error)
            }
        }
    }

    func stop() { upload?.cancel() }

    func reset() {
        screen = .ready
        isOctatrackWaiting = false
    }

    /// Sends off the main actor, so a busy window can never hold up the upload. The window shows the newest
    /// progress whenever it has time.
    private func sendShowingProgress(
        _ messages: [[UInt8]], bytesPerSecond: Double, to sink: some MessageSink
    ) async throws {
        let (updates, feed) = AsyncStream.makeStream(of: UploadProgress.self, bufferingPolicy: .bufferingNewest(1))
        let display = Task { for await progress in updates { screen = .sending(progress) } }
        let sending = Task.detached(priority: .userInitiated) {
            defer { feed.finish() }
            try await Uploader.send(messages, bytesPerSecond: bytesPerSecond, to: sink) { feed.yield($0) }
        }
        let result = await withTaskCancellationHandler {
            await sending.result
        } onCancel: {
            sending.cancel()
        }
        await display.value
        try result.get()
    }

    private func refreshDestinations() {
        destinations = outputs?.destinations() ?? []
        if !destinations.contains(where: { $0.id == destinationID }) {
            let hardware = destinations.filter(\.isHardware)
            destinationID = hardware.count == 1 ? hardware.first?.id : nil
        }
    }

    private static func inspect(_ url: URL) -> FileCheck {
        do {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= largestFile else { throw FirmwareFileError.notSysEx }
            return .ready(try FirmwareFile(bytes: [UInt8](try Data(contentsOf: url))))
        } catch FirmwareFileError.otherDevice {
            return .refused(
                title: "Not an Octatrack file", text: "This is for another Elektron machine, so it cannot be sent.")
        } catch FirmwareFileError.notSysEx {
            return .refused(title: "Not a firmware file", text: "Choose an Octatrack firmware file that ends in .syx.")
        } catch FirmwareFileError.damaged(let reason) {
            return .refused(title: "Damaged file", text: "\(reason) Download or copy it again.")
        } catch {
            return .refused(title: "The file cannot be opened", text: "It may have been moved. Choose it again.")
        }
    }

    private static func explain(_ error: Error) -> String {
        let cause =
            error as? MIDIOutputError == .disconnected
            ? "The MIDI interface was disconnected." : "macOS could not send to the MIDI interface (\(error))."
        return "\(cause) \(interruptedAdvice)"
    }
}
