import Foundation

/// Where messages go: a MIDI output in the app, a recorder in tests.
protocol MessageSink: Sendable {
    func send(_ message: [UInt8]) throws
}

/// How fast bytes leave the Mac. A MIDI DIN cable carries at most 3,125 bytes per second.
enum UploadSpeed: String, CaseIterable, Sendable {
    case normal
    case slow

    var bytesPerSecond: Double {
        switch self {
        case .normal: 3000
        case .slow: 1500
        }
    }
}

struct UploadProgress: Equatable, Sendable {
    let sentMessages: Int
    let totalMessages: Int
    let secondsLeft: Int

    var fraction: Double { totalMessages == 0 ? 0 : Double(sentMessages) / Double(totalMessages) }
}

enum Uploader {
    /// Sends `messages` in order, waiting after each one for as long as the cable needs to carry it.
    /// A delay on the Mac's side is never made up by sending faster afterwards.
    /// - Parameters:
    ///   - messages: complete SysEx messages.
    ///   - bytesPerSecond: the pace.
    ///   - sink: receives each message.
    ///   - onProgress: called after each message. It must not block, or the Octatrack is left waiting.
    /// - Throws: the sink's error, or `CancellationError` when the task is cancelled.
    static func send(
        _ messages: [[UInt8]],
        bytesPerSecond: Double,
        to sink: some MessageSink,
        onProgress: @Sendable (UploadProgress) -> Void
    ) async throws {
        let clock = ContinuousClock()
        var bytesLeft = messages.reduce(0) { $0 + $1.count }
        var due = clock.now
        for (index, message) in messages.enumerated() {
            try Task.checkCancellation()
            due = max(due, clock.now)
            try sink.send(message)
            due += .seconds(Double(message.count) / bytesPerSecond)
            bytesLeft -= message.count
            let secondsLeft = Int((Double(bytesLeft) / bytesPerSecond).rounded(.up))
            onProgress(
                UploadProgress(sentMessages: index + 1, totalMessages: messages.count, secondsLeft: secondsLeft))
            let isLast = index == messages.count - 1
            do {
                try await clock.sleep(until: due, tolerance: .zero)
            } catch  where isLast {
                // Everything is already sent, so this is not an interrupted upload.
            }
        }
    }
}
