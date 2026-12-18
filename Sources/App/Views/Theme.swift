import SwiftUI

/// Colours of the approved mock-up.
enum Theme {
    static let window = Color(hex: 0xECEEEF)
    static let ink = Color(hex: 0x1B1F22)
    static let quietInk = Color(hex: 0x4D565B)
    static let accent = Color(hex: 0xB3470B)
    static let track = Color(hex: 0xCBD0D3)
    static let border = Color(hex: 0xA9B0B4)
    static let dropBlue = Color(hex: 0x0A84FF)
}

/// The tinted boxes that say how things stand.
enum NoteStyle {
    case good, caution, stop, info

    var background: Color {
        switch self {
        case .good: Color(hex: 0xD9EADF)
        case .caution: Color(hex: 0xFFF1C9)
        case .stop: Color(hex: 0xF6D9D5)
        case .info: Color(hex: 0xDBE8F4)
        }
    }

    var ink: Color {
        switch self {
        case .good: Color(hex: 0x123D22)
        case .caution: Color(hex: 0x4A3500)
        case .stop: Color(hex: 0x6B1710)
        case .info: Color(hex: 0x12324F)
        }
    }
}

struct Note: View {
    let style: NoteStyle
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).fontWeight(.semibold)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(style.ink)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.background, in: RoundedRectangle(cornerRadius: 7))
        .accessibilityElement(children: .combine)
    }
}

struct MainButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(isEnabled ? Color.white : Theme.quietInk)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(isEnabled ? Theme.accent : Theme.track, in: RoundedRectangle(cornerRadius: 8))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(Rectangle())
    }
}

extension Color {
    fileprivate init(hex: Int) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
