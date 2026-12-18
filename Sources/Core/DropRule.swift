import Foundation

/// Decides which dropped file, if any, becomes the chosen firmware file.
enum DropRule {
    /// - Parameter urls: the files in the drop, in drag order.
    /// - Parameter isSending: whether an upload is running.
    /// - Returns: the first file URL, or nil when the drop must be ignored.
    static func fileToChoose(from urls: [URL], isSending: Bool) -> URL? {
        guard !isSending, let first = urls.first, first.isFileURL else { return nil }
        return first
    }
}
