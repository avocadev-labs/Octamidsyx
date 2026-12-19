import CryptoKit
import Foundation

/// Why a file cannot be sent to an Octatrack.
enum FirmwareFileError: Error, Equatable {
    case notSysEx
    case otherDevice
    case damaged(String)
}

/// An Octatrack firmware `.syx` whose every message has been checked.
///
/// Transport: data messages `F0 00 20 3C <device> 00 7E <checksum: 2 nibbles> <offset: 6 nibbles> <8-in-7 data> F7`
/// with up to 63 bytes each, then one empty data message, then an end marker `… 00 7F <length: 6 nibbles> F7`.
struct FirmwareFile: Sendable {
    static let octatrackID: UInt8 = 0x05
    static let stockSHA256 = "0a8d2d2b35c2cc78fa338576adc1af0cbc094cef973255103165c73edd87f2b6"

    private static let maker: [UInt8] = [0x00, 0x20, 0x3C]
    private static let dataCommand: UInt8 = 0x7E
    private static let endCommand: UInt8 = 0x7F
    private static let firstOffset = 0x4000
    private static let chunkSize = 63
    private static let containerMagic = Array("ELEK".utf8)

    let messages: [[UInt8]]
    /// The unpacked container the messages carry.
    let container: [UInt8]
    let isStock: Bool

    /// Checks `bytes` from start to end.
    /// - Parameter bytes: the whole `.syx` file.
    /// - Throws: `FirmwareFileError` when it is not a complete, undamaged Octatrack firmware file.
    init(bytes: [UInt8]) throws {
        messages = try Self.split(bytes)
        guard messages.count >= 3 else { throw FirmwareFileError.notSysEx }
        for message in messages {
            guard message.count >= 8, Array(message[1...3]) == Self.maker else { throw FirmwareFileError.notSysEx }
            guard message[4] == Self.octatrackID else { throw FirmwareFileError.otherDevice }
        }
        container = try Self.unpack(messages)
        guard container.starts(with: Self.containerMagic) else {
            throw FirmwareFileError.damaged("It holds no Elektron firmware.")
        }
        isStock = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() == Self.stockSHA256
    }

    private static func split(_ bytes: [UInt8]) throws -> [[UInt8]] {
        guard bytes.first == 0xF0 else { throw FirmwareFileError.notSysEx }
        var messages: [[UInt8]] = []
        var start = 0
        while start < bytes.count {
            guard bytes[start] == 0xF0, let end = bytes[start...].firstIndex(of: 0xF7) else {
                throw FirmwareFileError.damaged("Message \(messages.count + 1) is cut off.")
            }
            let message = Array(bytes[start...end])
            guard message.dropFirst().dropLast().allSatisfy({ $0 < 0x80 }) else {
                throw FirmwareFileError.damaged("Message \(messages.count + 1) holds invalid bytes.")
            }
            messages.append(message)
            start = end + 1
        }
        return messages
    }

    private static func unpack(_ messages: [[UInt8]]) throws -> [UInt8] {
        let head = [0xF0] + maker + [octatrackID, 0x00]
        guard let end = messages.last, end.count == 14, end.starts(with: head + [endCommand]),
            messages[messages.count - 2] == head + [dataCommand, 0xF7]
        else { throw FirmwareFileError.damaged("The end of the file is missing.") }

        let dataMessages = messages.dropLast(2)
        var container: [UInt8] = []
        for (index, message) in dataMessages.enumerated() {
            let damaged = FirmwareFileError.damaged("Message \(index + 1) fails its check.")
            guard message.count >= 18, message.starts(with: head + [dataCommand]),
                message[7...14].allSatisfy({ $0 <= 0x0F })
            else { throw damaged }
            let offset = Array(message[9...14])
            let data = unpack8in7(message[15..<(message.count - 1)])
            let isLast = index == dataMessages.count - 1
            guard value(offset) == firstOffset + container.count,
                data.count == chunkSize || (isLast && (1..<chunkSize).contains(data.count)),
                checksum(data, offset: offset) == message[7] << 4 | message[8]
            else { throw damaged }
            container += data
        }
        guard value(Array(end[7...12])) == container.count else {
            throw FirmwareFileError.damaged("Some messages are missing.")
        }
        return container
    }

    /// Joins nibbles, highest first.
    static func value(_ nibbles: [UInt8]) -> Int {
        nibbles.reduce(0) { $0 << 4 | Int($1) }
    }

    /// Elektron's message checksum, as the stock bootloader computes it: the three offset bytes
    /// (nibble pairs) plus the unpacked `data`, modulo 256. Files past offset 0x80000 need all of n0/n1.
    static func checksum(_ data: [UInt8], offset: [UInt8]) -> UInt8 {
        let offsetSum = stride(from: 0, to: 6, by: 2).reduce(0) { $0 + Int(offset[$1] << 4 | offset[$1 + 1]) }
        return UInt8(truncatingIfNeeded: data.reduce(offsetSum) { $0 + Int($1) })
    }

    private static func unpack8in7(_ packed: ArraySlice<UInt8>) -> [UInt8] {
        var data: [UInt8] = []
        var highBits: UInt8 = 0
        for (index, byte) in packed.enumerated() {
            let position = index % 8
            if position == 0 {
                highBits = byte
            } else {
                data.append(byte | ((highBits >> UInt8(7 - position)) & 1) << 7)
            }
        }
        return data
    }
}
