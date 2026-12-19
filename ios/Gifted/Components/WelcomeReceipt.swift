import SwiftUI

/// The sample receipt on the welcome page, tilted a little, with Tag peeking over the top.
struct WelcomeReceipt: View {
    private let lines: [(String, String)] = [
        (L("Pour-over kit", "Набор для пуровера"), "$38"),
        (L("Trailing pothos", "Ампельный потос"), "$29"),
        (L("Cedar candle", "Кедровая свеча"), "$32"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            Text("Gifted")
                .font(.giftedDisplay(30, weight: .bold))
                .foregroundStyle(Palette.espresso)
            Text(L("Gift receipt no. 0001", "Подарочный чек № 0001"))
                .font(.giftedMono(12))
                .foregroundStyle(Palette.ink)
                .padding(.top, 2)

            DashedRule().padding(.vertical, 12)

            VStack(spacing: 4) {
                ForEach(lines, id: \.0) { line in
                    HStack {
                        Text(line.0)
                        Spacer(minLength: 8)
                        Text(line.1)
                    }
                }
            }
            .font(.giftedMono(13))
            .foregroundStyle(Palette.espresso)

            DashedRule().padding(.vertical, 12)

            HStack {
                Text(L("For Julia", "Для Джулии"))
                Spacer(minLength: 8)
                Text(Words.show("Graduation"))
            }
            .font(.giftedMono(13, weight: .medium))
            .foregroundStyle(Palette.espresso)

            Barcode()
                .frame(height: 34)
                .padding(.top, 14)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 22)
        .padding(.top, 22)
        .padding(.bottom, 22)
        .frame(maxWidth: 260)
        .background(Palette.paper, in: ReceiptShape(tooth: 10, zigzagTop: false))
        .overlay(alignment: .topTrailing) {
            TagView(pose: .waving, height: 72)
                .rotationEffect(.degrees(4))
                .offset(x: -8, y: -64)
        }
        .rotationEffect(.degrees(-3))
        .shadow(color: Palette.espresso.opacity(0.12), radius: 12, y: 8)
        .padding(.top, 64)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("A sample gift receipt, with Tag waving hello", "Пример подарочного чека, Таг машет рукой"))
    }
}

/// Black and white bars that look like a receipt's barcode.
private struct Barcode: View {
    private let pattern: [CGFloat] = [2, 1, 1, 2, 3, 1, 1, 1, 2, 2, 1, 3, 1, 1, 2, 1, 3, 2, 1, 1, 2, 1, 1, 3, 2, 1, 1, 2, 1, 2, 3, 1]

    var body: some View {
        Canvas { context, size in
            let total = pattern.reduce(0, +)
            let unit = size.width / total
            var x: CGFloat = 0
            for (index, width) in pattern.enumerated() {
                let w = width * unit
                if index.isMultiple(of: 2) {
                    context.fill(Path(CGRect(x: x, y: 0, width: w, height: size.height)), with: .color(Palette.espresso))
                }
                x += w
            }
        }
        .accessibilityHidden(true)
    }
}
