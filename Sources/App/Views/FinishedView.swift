import SwiftUI

struct FinishedView: View {
    let messages: Int
    let again: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Everything was sent").font(.system(size: 24, weight: .bold)).padding(.top, 16)
            Text("\(messages.formatted()) of \(messages.formatted()) messages sent.").monospacedDigit()
            Note(
                style: .info, title: "Now look at the Octatrack.",
                text: "The Mac cannot see whether it accepted the file. Wait for it to finish and restart by itself.")
            Text("If it shows an error, open its startup menu again and resend with Speed set to Slow.")
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Send another file", action: again).buttonStyle(MainButtonStyle())
        }
    }
}
