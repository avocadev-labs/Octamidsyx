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
                dropHint
            }
            field("Send to MIDI output") {
                MenuField("Send to MIDI output", value: destinationLabel) {
                    Picker("Send to MIDI output", selection: $store.destinationID) {
                        ForEach(store.destinations) { Text(label($0)).tag(Optional($0.id)) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            }
            field("Speed") {
                MenuField("Speed", value: label(store.speed)) {
                    Picker("Speed", selection: $store.speed) {
                        ForEach(UploadSpeed.allCases, id: \.self) { Text(label($0)).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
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
        MenuField("Firmware file", value: store.file?.lastPathComponent ?? "Choose a file…") {
            ForEach(store.recentFiles, id: \.self) { url in
                Button(url.lastPathComponent) { store.choose(url) }
            }
            Divider()
            Button("Choose a file…") { isChoosing = true }
        }
    }

    private var dropHint: some View {
        Text("or drag a .syx file anywhere onto this window")
            .font(.system(size: 13))
            .foregroundStyle(Theme.quietInk)
            .frame(maxWidth: .infinity)
            .padding(10)
            .overlay(
                RoundedRectangle(cornerRadius: 8).stroke(Theme.border, style: StrokeStyle(lineWidth: 2, dash: [6, 4])))
    }

    private var destinationLabel: String {
        if let chosen = store.destinations.first(where: { $0.id == store.destinationID }) { return label(chosen) }
        return store.destinations.isEmpty ? "No MIDI output found" : "Choose an output"
    }

    private func label(_ destination: MIDIDestination) -> String {
        destination.isHardware ? destination.name : "\(destination.name) (software, not a cable)"
    }

    private func label(_ speed: UploadSpeed) -> String {
        switch speed {
        case .normal: "Normal, about 4 minutes"
        case .slow: "Slow, about 8 minutes (after an error)"
        }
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
