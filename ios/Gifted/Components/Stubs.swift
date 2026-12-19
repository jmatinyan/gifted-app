import SwiftUI

/// The ticket-stub pill used for every choice on the Ask screen, as a button.
struct TicketPill: View {
    var number: String?
    var label: String
    var isOn: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            TicketStub(number: number, label: label, isOn: isOn)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// How a ticket-stub pill looks. It grows with the phone's text size and never stretches taller than its words need.
struct TicketStub: View {
    var number: String?
    var label: String
    var isOn: Bool

    var body: some View {
        HStack(spacing: 0) {
            if let number {
                Text(number)
                    .font(.giftedMono(11, weight: .medium))
                    .foregroundStyle(isOn ? Palette.pink : Palette.ink)
                    .padding(.leading, 14)
                    .padding(.trailing, 8)
                    .frame(maxHeight: .infinity)
                    .overlay(alignment: .trailing) {
                        VLine()
                            .stroke(isOn ? Palette.pink.opacity(0.6) : Palette.edge, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            .frame(width: 1)
                            .padding(.vertical, 7)
                    }
            }
            Text(label)
                .font(.giftedMono(14, weight: isOn ? .semibold : .regular))
                .foregroundStyle(isOn ? Palette.paper : Palette.espresso)
                .lineLimit(1)
                .fixedSize()
                .padding(.leading, number == nil ? 16 : 9)
                .padding(.trailing, 16)
        }
        .frame(minHeight: 40)
        .fixedSize(horizontal: false, vertical: true)
        .background(isOn ? Palette.espresso : Palette.paper, in: TicketShape())
        .overlay(TicketShape().stroke(isOn ? Palette.espresso : Palette.edge, lineWidth: 1))
        .contentShape(TicketShape())
    }
}

/// A colored swatch and serif heading over each Ask section.
struct SectionLabel<Trailing: View>: View {
    var title: String
    var swatch: Color
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(swatch)
                .frame(width: 7, height: 20)
                .alignmentGuide(.firstTextBaseline) { d in d[.bottom] - 4 }
            Text(title)
                .font(.giftedDisplay(19))
                .foregroundStyle(Palette.espresso)
            Spacer(minLength: 8)
            trailing()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

extension SectionLabel where Trailing == EmptyView {
    init(title: String, swatch: Color) {
        self.init(title: title, swatch: swatch) { EmptyView() }
    }
}

/// The small square X in the top corner of full screens.
struct CloseButton: View {
    var label = L("Close", "Закрыть")
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.espresso)
                .frame(width: 30, height: 30)
                .background(Palette.paper, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Palette.edge, lineWidth: 1))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// The big pink button, like "Print my 5 picks".
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.giftedText(16, weight: .semibold))
            .foregroundStyle(Palette.espresso)
            .multilineTextAlignment(.center)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: GiftedButton.height)
            .background(Palette.pink, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.espresso.opacity(0.15), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// One height for both button styles, so a pink button and a paper button match side by side.
enum GiftedButton {
    static let height: CGFloat = 52
}

/// A paper button with a brown outline, for second choices.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.giftedText(16, weight: .medium))
            .foregroundStyle(Palette.espresso)
            .multilineTextAlignment(.center)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: GiftedButton.height)
            .background(Palette.paper, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Palette.edge, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var giftedPrimary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var giftedSecondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

/// A round chip with someone's initials.
struct Avatar: View {
    var person: Person
    var size: CGFloat = 52

    var body: some View {
        let colors = Palette.avatarColors
        // A steady color per name (hashValue changes on every launch).
        let seed = person.name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        let color = colors[seed % colors.count]
        Text(person.initials)
            .font(.giftedDisplay(size * 0.36))
            .foregroundStyle(Palette.espresso)
            .frame(width: size, height: size)
            .background(color.opacity(0.55), in: Circle())
            .overlay(Circle().stroke(Palette.paper, lineWidth: 2))
            .accessibilityHidden(true)
    }
}

/// A paper card with a light outline, used for lists.
struct PaperCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.paper, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.twine, lineWidth: 1))
    }
}
