import SwiftUI

struct SendingView: View {
    let progress: UploadProgress
    let stop: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Sending to the Octatrack").font(.system(size: 24, weight: .bold)).padding(.top, 16)
            bar
            HStack {
                Text("\(progress.sentMessages.formatted()) of \(progress.totalMessages.formatted()) messages")
                Spacer()
                Text("\(progress.secondsLeft / 60):\(String(format: "%02d", progress.secondsLeft % 60)) left")
            }
            .monospacedDigit()
            Note(
                style: .caution, title: "Leave the power and cables alone.",
                text: "The Mac stays awake until this finishes. Keep its lid open.")
            Spacer(minLength: 0)
            Button("Stop sending", action: stop).buttonStyle(QuietButtonStyle())
            Text(
                "If you stop, the Octatrack may not start normally. Open its startup menu again and send the whole file from the beginning."
            )
            .font(.system(size: 13))
            .foregroundStyle(Theme.quietInk)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var bar: some View {
        GeometryReader { space in
            Capsule().fill(Theme.track)
            Capsule().fill(Theme.accent).frame(width: space.size.width * progress.fraction)
        }
        .frame(height: 14)
        .accessibilityElement()
        .accessibilityLabel("Upload progress")
        .accessibilityValue(progress.fraction.formatted(.percent.precision(.fractionLength(0))))
    }
}
