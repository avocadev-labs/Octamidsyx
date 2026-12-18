import SwiftUI

/// Covers the window while a file is dragged over it.
struct DropOverlay: View {
    var body: some View {
        VStack(spacing: 6) {
            Text("Drop to choose this firmware file").font(.system(size: 17, weight: .semibold))
            Text("It is checked first. Nothing is sent.").foregroundStyle(Theme.quietInk)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.dropBlue.opacity(0.14))
        .border(Theme.dropBlue, width: 3)
        .allowsHitTesting(false)
    }
}
