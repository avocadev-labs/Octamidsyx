import SwiftUI
import UniformTypeIdentifiers

struct ReadyView: View {
    @ObservedObject var store: UploadStore
    @State private var isChoosing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            field("Firmware file") {
                fileMenu
                fileNote
            }
            field("Send to MIDI output") {
                Picker("Send to MIDI output", selection: $store.destinationID) {
                    Text(store.destinations.isEmpty ? "No MIDI output found" : "Choose an output")
                        .tag(MIDIDestination.ID?.none)
                    ForEach(store.destinations) { Text($0.name).tag(Optional($0.id)) }
                }
                .labelsHidden()
            }
            field("Speed") {
                Picker("Speed", selection: $store.speed) {
                    Text("Normal, about 4 minutes").tag(UploadSpeed.normal)
                    Text("Slow, about 8 minutes (after an error)").tag(UploadSpeed.slow)
                }
                .labelsHidden()
            }
            Toggle("The Octatrack is in MIDI UPGRADE and waiting", isOn: $store.isOctatrackWaiting)
                .toggleStyle(.checkbox)
            Spacer(minLength: 0)
            Button("Send to Octatrack", action: store.send)
                .buttonStyle(MainButtonStyle())
                .disabled(!store.canSend)
        }
        .controlSize(.large)
        .fileImporter(
            isPresented: $isChoosing, allowedContentTypes: [UTType(filenameExtension: "syx") ?? .data, .data]
        ) { result in
            if case .success(let url) = result { store.choose(url) }
        }
    }

    private var fileMenu: some View {
        Menu {
            ForEach(store.recentFiles, id: \.self) { url in
                Button(url.lastPathComponent) { store.choose(url) }
            }
            Divider()
            Button("Choose a file…") { isChoosing = true }
        } label: {
            Text(store.file?.lastPathComponent ?? "Choose a file…").lineLimit(1).truncationMode(.middle)
        }
        .accessibilityLabel("Firmware file")
    }

    @ViewBuilder private var fileNote: some View {
        switch store.check {
        case .none:
            Note(style: .info, title: "No file yet", text: "Choose the Octatrack firmware file that ends in .syx.")
        case .ready(let firmware) where firmware.isStock:
            Note(style: .good, title: "Octatrack, stock 1.40C", text: "Matches the official Elektron file.")
        case .ready:
            Note(
                style: .caution, title: "Octatrack, not the stock 1.40C file",
                text: "The file is complete. Keep the stock 1.40C file ready.")
        case .refused(let title, let text):
            Note(style: .stop, title: title, text: text)
        }
    }

    private func field(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).fontWeight(.semibold)
            content()
        }
    }
}
