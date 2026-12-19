import CoreMIDI
import CryptoKit
import Foundation

/// Collects bytes from any thread.
final class Recorder: MessageSink, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [UInt8] = []

    var bytes: [UInt8] { lock.withLock { stored } }
    func append(_ new: [UInt8]) { lock.withLock { stored += new } }
    func send(_ message: [UInt8]) throws { append(message) }
}

struct FailingSink: MessageSink {
    func send(_ message: [UInt8]) throws { throw MIDIOutputError.disconnected }
}

var passed = 0
var failed = 0

@MainActor func check(_ name: String, _ condition: Bool) {
    if condition { passed += 1 } else { failed += 1 }
    if !condition { print("FAIL \(name)") }
}

func hex(_ digest: SHA256Digest) -> String { digest.map { String(format: "%02x", $0) }.joined() }

func parseError(_ bytes: [UInt8]) -> FirmwareFileError? {
    do {
        _ = try FirmwareFile(bytes: bytes)
        return nil
    } catch { return error as? FirmwareFileError }
}

func isDamaged(_ bytes: [UInt8]) -> Bool {
    if case .damaged = parseError(bytes) { true } else { false }
}

@MainActor func testFirmwareFile() throws {
    let container = Fixture.container(count: 1000)
    let good = Fixture.syx(container)
    let file = try FirmwareFile(bytes: good)
    check("unpacks the container", file.container == container)
    check("keeps every byte to send", file.messages.flatMap { $0 } == good)
    // SHA-256 of the same container packed by elekloader's separate Python encoder.
    let reference = "88c336a4056a84bda81b1eae8b01e3505e5cdce43d550b7710d4f04d8b007d32"
    let packed = Fixture.syx(Fixture.container(count: 1008))
    check("packs as elekloader does", hex(SHA256.hash(data: packed)) == reference)
    check("a made-up file is not stock", !file.isStock)
    check("a last message of 63 bytes is fine", parseError(Fixture.syx(Fixture.container(count: 126))) == nil)
    check("refuses another Elektron machine", parseError(Fixture.syx(container, device: 0x07)) == .otherDevice)
    check("refuses an empty file", parseError([]) == .notSysEx)
    check("refuses other files", parseError(Array("ELUP card file".utf8)) == .notSysEx)
    check("refuses a file that stops early", isDamaged(Array(good.dropLast(14))))
    check("refuses a message that stops early", isDamaged(Array(good.dropLast(3))))
    check("refuses a missing message", isDamaged(Array(good[..<88] + good[176...])))
    check("refuses swapped messages", isDamaged(Array(good[88..<176] + good[..<88] + good[176...])))
    var missed = 0
    for index in 15..<87 {
        var flipped = good
        flipped[index] ^= 0x01
        if isDamaged(flipped) { continue }
        // The unused high-bit positions of a short last group may change without changing the firmware.
        if try FirmwareFile(bytes: flipped).container != container { missed += 1 }
    }
    check("notices any flipped data bit", missed == 0)
    check("refuses a container without ELEK", isDamaged(Fixture.syx([UInt8](repeating: 1, count: 200))))
}

@MainActor func testPaceAndCancel() async throws {
    let file = try FirmwareFile(bytes: Fixture.syx(Fixture.container(count: 2000)))
    let total = file.messages.reduce(0) { $0 + $1.count }
    let clock = ContinuousClock()
    let recorder = Recorder()
    let duration = try await clock.measure {
        try await Uploader.send(file.messages, bytesPerSecond: 3000, to: recorder) { _ in }
    }
    let expected = Double(total) / 3000
    let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
    check("sends everything in order", recorder.bytes == file.messages.flatMap { $0 })
    check("never faster than the pace", seconds >= expected)
    check("not much slower than the pace", seconds < expected * 1.25)

    let cancelled = Recorder()
    let task = Task { try await Uploader.send(file.messages, bytesPerSecond: 3000, to: cancelled) { _ in } }
    try await Task.sleep(for: .milliseconds(100))
    task.cancel()
    let result = await task.result
    if case .failure(let error) = result {
        check("stopping reports a cancel", error is CancellationError)
    } else {
        check("stopping reports a cancel", false)
    }
    check("stopping sends only whole messages", cancelled.bytes.last == 0xF7 && cancelled.bytes.count < total)

    var sinkError: MIDIOutputError?
    do {
        try await Uploader.send(file.messages, bytesPerSecond: 3000, to: FailingSink()) { _ in }
    } catch { sinkError = error as? MIDIOutputError }
    check("a MIDI error ends the upload", sinkError == .disconnected)
}

/// Outside the main actor, because CoreMIDI calls the block on its own thread.
nonisolated func createInput(
    _ name: String, client: MIDIClientRef, input: inout MIDIEndpointRef, recorder: Recorder
) -> OSStatus {
    MIDIDestinationCreateWithBlock(client, name as CFString, &input) { list, _ in
        for packet in list.unsafeSequence() { recorder.append(Array(packet.bytes())) }
    }
}

/// Sends through CoreMIDI to a virtual input of this process and compares every byte.
@MainActor func testThroughCoreMIDI(_ file: FirmwareFile, bytesPerSecond: Double) async throws {
    let name = "Octamidisyx test \(getpid())"
    let recorder = Recorder()
    let changes = Recorder()
    var client = MIDIClientRef()
    var input = MIDIEndpointRef()
    check("test client", MIDIClientCreateWithBlock(name as CFString, &client, nil) == noErr)
    let status = createInput(name, client: client, input: &input, recorder: recorder)
    check("test input", status == noErr)
    let outputs = try MIDIOutputs(onChange: { changes.append([1]) })
    guard let destination = outputs.destinations().first(where: { $0.name.contains(name) }) else {
        check("the test input is listed", false)
        return
    }
    check("a software port is marked", !destination.isHardware)
    let sink = outputs.sink(to: destination)
    try await Uploader.send(file.messages, bytesPerSecond: bytesPerSecond, to: sink) { _ in }
    try await Task.sleep(for: .milliseconds(300))
    check("CoreMIDI delivers every byte", recorder.bytes == file.messages.flatMap { $0 })
    MIDIEndpointDispose(input)
    try await Task.sleep(for: .milliseconds(300))
    check("a removed output is noticed", !changes.bytes.isEmpty)
    var sinkError: MIDIOutputError?
    do { try sink.send([0xF0, 0xF7]) } catch { sinkError = error as? MIDIOutputError }
    check("an unplugged output is an error", sinkError == .disconnected)
    MIDIClientDispose(client)
}

@MainActor func testDropRule() {
    let first = URL(fileURLWithPath: "/tmp/a.syx")
    let second = URL(fileURLWithPath: "/tmp/b.syx")
    check("a drop uses the first file", DropRule.fileToChoose(from: [first, second], isSending: false) == first)
    check("a drop during an upload is ignored", DropRule.fileToChoose(from: [first], isSending: true) == nil)
    check("an empty drop is ignored", DropRule.fileToChoose(from: [], isSending: false) == nil)
    check(
        "a web link is ignored",
        DropRule.fileToChoose(from: [URL(string: "https://x.y/a.syx")!], isSending: false) == nil)
}

testDropRule()
try testFirmwareFile()
try await testPaceAndCancel()
try await testThroughCoreMIDI(
    try FirmwareFile(bytes: Fixture.syx(Fixture.container(count: 20_000))), bytesPerSecond: 60_000)

// Real files stay outside the repo: STOCK_SYX, OTHER_OCTATRACK_SYX and RYTM_SYX name them.
let environment = ProcessInfo.processInfo.environment
func localFile(_ key: String) throws -> [UInt8]? {
    try environment[key].map { [UInt8](try Data(contentsOf: URL(fileURLWithPath: $0))) }
}
if let bytes = try localFile("STOCK_SYX") {
    let stock = try FirmwareFile(bytes: bytes)
    check("the stock file is recognised", stock.isStock)
    try await testThroughCoreMIDI(stock, bytesPerSecond: Double(environment["REAL_PACE"] ?? "") ?? 100_000)
}
if let bytes = try localFile("OTHER_OCTATRACK_SYX") {
    check("another Octatrack file is accepted, not as stock", !(try FirmwareFile(bytes: bytes)).isStock)
}
if let bytes = try localFile("RYTM_SYX") {
    check("the Rytm file is refused", parseError(bytes) == .otherDevice)
}

// The bootloader sums the three offset bytes; offsets from 0x80000 up set the high bit of n1.
check("checksum below 0x80000", FirmwareFile.checksum([1], offset: [0, 7, 0xA, 0xA, 0xF, 8]) == 0xAA)
check("checksum at 0x80002 keeps n1 bit 3", FirmwareFile.checksum([1], offset: [0, 8, 0, 0, 0, 2]) == 0x0B)
check("checksum uses n0", FirmwareFile.checksum([], offset: [1, 0, 0, 0, 0, 0]) == 0x10)

print("\(passed) passed, \(failed) failed")
exit(failed == 0 ? 0 : 1)
