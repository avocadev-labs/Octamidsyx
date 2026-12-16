import CoreMIDI

enum MIDIOutputError: Error, Equatable {
    case unavailable(OSStatus)
    case disconnected
    case sendFailed(OSStatus)
}

struct MIDIDestination: Identifiable, Hashable, Sendable {
    let id: MIDIUniqueID
    let name: String
}

/// The Mac's MIDI outputs.
struct MIDIOutputs: Sendable {
    private let port: MIDIPortRef

    /// - Parameter onChange: called, on a CoreMIDI thread, when MIDI devices come or go.
    init(onChange: @escaping @Sendable () -> Void) throws {
        var client = MIDIClientRef()
        let clientStatus = MIDIClientCreateWithBlock("Octamidsyx" as CFString, &client) { notification in
            if notification.pointee.messageID == .msgSetupChanged { onChange() }
        }
        guard clientStatus == noErr else { throw MIDIOutputError.unavailable(clientStatus) }
        var port = MIDIPortRef()
        let portStatus = MIDIOutputPortCreate(client, "Upload" as CFString, &port)
        guard portStatus == noErr else { throw MIDIOutputError.unavailable(portStatus) }
        self.port = port
    }

    /// Outputs that can reach the startup menu. The Octatrack's own USB port is left out: its startup menu only
    /// listens to the 5-pin MIDI IN.
    func destinations() -> [MIDIDestination] {
        (0..<MIDIGetNumberOfDestinations()).compactMap { index in
            let endpoint = MIDIGetDestination(index)
            var id = MIDIUniqueID()
            var name: Unmanaged<CFString>?
            guard MIDIObjectGetIntegerProperty(endpoint, kMIDIPropertyUniqueID, &id) == noErr,
                MIDIObjectGetStringProperty(endpoint, kMIDIPropertyDisplayName, &name) == noErr,
                let name = name?.takeRetainedValue() as String?,
                !name.localizedCaseInsensitiveContains("octatrack")
            else { return nil }
            return MIDIDestination(id: id, name: name)
        }
    }

    /// A sink that sends to `destination`, or fails once it is unplugged.
    func sink(to destination: MIDIDestination) -> some MessageSink {
        MIDIDestinationSink(port: port, destinationID: destination.id)
    }
}

private struct MIDIDestinationSink: MessageSink {
    let port: MIDIPortRef
    let destinationID: MIDIUniqueID

    func send(_ message: [UInt8]) throws {
        var endpoint = MIDIObjectRef()
        var type = MIDIObjectType.other
        var offline: Int32 = 0
        // Looked up every time: CoreMIDI accepts messages for an unplugged device without an error.
        guard MIDIObjectFindByUniqueID(destinationID, &endpoint, &type) == noErr else {
            throw MIDIOutputError.disconnected
        }
        if MIDIObjectGetIntegerProperty(endpoint, kMIDIPropertyOffline, &offline) == noErr, offline != 0 {
            throw MIDIOutputError.disconnected
        }
        let size = MemoryLayout<MIDIPacketList>.size + message.count
        let buffer = UnsafeMutableRawPointer.allocate(
            byteCount: size, alignment: MemoryLayout<MIDIPacketList>.alignment)
        defer { buffer.deallocate() }
        let list = buffer.bindMemory(to: MIDIPacketList.self, capacity: 1)
        _ = MIDIPacketListAdd(list, size, MIDIPacketListInit(list), 0, message.count, message)
        guard list.pointee.numPackets == 1 else { throw MIDIOutputError.sendFailed(kMIDIMessageSendErr) }
        let status = MIDISend(port, endpoint, list)
        guard status == noErr else { throw MIDIOutputError.sendFailed(status) }
    }
}
