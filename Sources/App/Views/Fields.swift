import SwiftUI

/// The white full-width box shared by menus and plain buttons.
struct FieldBox: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.border))
            .contentShape(Rectangle())
    }
}

/// A menu that looks like a form field and shows its current value.
struct MenuField<Items: View>: View {
    private let title: String
    private let value: String
    private let items: Items

    init(_ title: String, value: String, @ViewBuilder items: () -> Items) {
        self.title = title
        self.value = value
        self.items = items()
    }

    var body: some View {
        Menu {
            items
        } label: {
            HStack {
                Text(value).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 8)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .semibold))
            }
            .modifier(FieldBox())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }
}

/// A full-width button for the less likely action.
struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(FieldBox()).opacity(configuration.isPressed ? 0.7 : 1)
    }
}
