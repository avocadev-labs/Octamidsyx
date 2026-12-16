import Foundation

/// Builds firmware-shaped files, so no Elektron file is needed in the repo.
enum Fixture {
    static func container(count: Int) -> [UInt8] {
        Array("ELEK".utf8) + (4..<count).map { UInt8(truncatingIfNeeded: $0 * 37 + $0 / 256) }
    }

    static func syx(_ container: [UInt8], device: UInt8 = FirmwareFile.octatrackID) -> [UInt8] {
        let head: [UInt8] = [0xF0, 0x00, 0x20, 0x3C, device, 0x00]
        var file: [UInt8] = []
        for start in stride(from: 0, to: container.count, by: 63) {
            let data = Array(container[start..<min(start + 63, container.count)])
            let offset = nibbles(0x4000 + start)
            let sum = FirmwareFile.checksum(data, offset: offset)
            file += head + [0x7E, sum >> 4, sum & 0x0F] + offset + pack(data) + [0xF7]
        }
        return file + head + [0x7E, 0xF7] + head + [0x7F] + nibbles(container.count) + [0xF7]
    }

    private static func nibbles(_ value: Int) -> [UInt8] {
        stride(from: 20, through: 0, by: -4).map { UInt8(value >> $0 & 0x0F) }
    }

    private static func pack(_ data: [UInt8]) -> [UInt8] {
        stride(from: 0, to: data.count, by: 7).flatMap { start -> [UInt8] in
            let group = data[start..<min(start + 7, data.count)]
            let highBits = group.enumerated().reduce(UInt8(0)) { $0 | ($1.element >> 7) << UInt8(6 - $1.offset) }
            return [highBits] + group.map { $0 & 0x7F }
        }
    }
}
